# Arquitectura desplegada

Cluster OpenNebula HA de 3 nodos simétricos (cada uno es plano de control **y**
de cálculo), con Galera para la base de datos y Ceph para almacenamiento
distribuido. Desplegado con Terraform (VMs KVM) + Ansible (todo el software).

```mermaid
flowchart TB
    subgraph internet["Red externa"]
        client["Cliente / operador<br/>(onecli, Sunstone, terraform)"]
    end

    client -->|"VIP 172.16.25.250:2633"| VIP

    subgraph manage["Red 'manage' (172.16.25.0/24, NAT) — bridge br0"]
        VIP(("VIP<br/>172.16.25.250<br/>sigue al líder RAFT"))
    end

    subgraph n1["onenodo1 (172.16.25.11)"]
        direction TB
        one1["oned (RAFT: follower/leader)"]
        gal1["MariaDB + Galera"]
        mon1["ceph-mon + ceph-mgr"]
        osd1["2x ceph-osd (/dev/vdb,/dev/vdc)"]
        kvm1["libvirtd / KVM"]
    end

    subgraph n2["onenodo2 (172.16.25.12)"]
        direction TB
        one2["oned (RAFT: follower/leader)"]
        gal2["MariaDB + Galera"]
        mon2["ceph-mon"]
        osd2["2x ceph-osd"]
        kvm2["libvirtd / KVM"]
    end

    subgraph n3["onenodo3 (172.16.25.13)"]
        direction TB
        one3["oned (RAFT: follower/leader)"]
        gal3["MariaDB + Galera"]
        mon3["ceph-mon"]
        osd3["2x ceph-osd"]
        kvm3["libvirtd / KVM"]
    end

    VIP -.-> one1
    VIP -.-> one2
    VIP -.-> one3

    one1 <-->|"RAFT log replication"| one2
    one2 <-->|"RAFT log replication"| one3
    one1 <-->|"RAFT log replication"| one3

    gal1 <-->|"wsrep (Galera ring)"| gal2
    gal2 <-->|"wsrep (Galera ring)"| gal3
    gal1 <-->|"wsrep (Galera ring)"| gal3

    osd1 & osd2 & osd3 -->|"pool 'one' (RBD)"| cephpool[("Ceph: ceph_system (SYSTEM_DS)<br/>cephds (IMAGE_DS)")]

    kvm1 & kvm2 & kvm3 -.->|"VMs de usuario<br/>(terravm-0, terravm-1)"| guestvms["Guest VMs"]

    subgraph netstack["Red 'netstack' (172.24.4.0/24, aislada) — overlay VXLAN"]
        vxlan45["vxlan-45 (VLAN 45)"]
        vxlan25["vxlan-25 (VLAN 25)"]
    end

    kvm1 & kvm2 & kvm3 -.-> netstack
```

## Componentes por capa

1. **Infraestructura (Terraform, `terraform/nodos`)**: 3 VMs KVM/libvirt
   (`onenodo1-3`), 8GB RAM / 2 vCPU / 20GB disco OS + 2×30GB discos Ceph cada
   una, con 2 NICs (`manage`, `netstack`).
2. **Base de datos (rol `galera`)**: MariaDB 10.6 + Galera, cluster
   multi-maestro síncrono de 3 nodos. `onenodo1` bootstrapea el cluster
   (`galera_new_cluster`); los otros se unen vía `wsrep_cluster_address`.
3. **Almacenamiento (rol `ceph`, `create_storage`)**: Ceph Reef desplegado con
   `cephadm`, 3 monitores + 6 OSDs (2 por nodo). Un pool RBD `one` respalda dos
   datastores de OpenNebula: `ceph_system` (SYSTEM_DS) y `cephds` (IMAGE_DS).
4. **Plano de control IaaS (rol `controlplane`)**: OpenNebula 6.10 en los 3
   nodos, backend MySQL (Galera), zona federada con RAFT para consenso de
   liderazgo. `RAFT_LEADER_HOOK`/`RAFT_FOLLOWER_HOOK` mueven la IP virtual
   (VIP `172.16.25.250`) al nodo que gana la elección.
5. **Plano de cálculo (rol `computeplane`)**: los 3 nodos también son
   hipervisores KVM registrados en OpenNebula (`onehost create`), habilitados
   para recibir VMs de usuario.
6. **Redes (rol `create_networks`, `add_openvswitch`)**: red `gestionlocal`
   (bridge `br0`, 172.16.25.0/24) para gestión, y dos overlays VXLAN
   (`vxlan-45`, `vxlan-25`) sobre Open vSwitch para tráfico de VMs de usuario.
7. **Recuperación ante fallos (rol `vm_ha_hooks`)**: hook `host_error.hook`
   registrado en OpenNebula para migrar automáticamente VMs de un host caído.

## Por qué 3 nodos

RAFT y Galera requieren quórum: con 3 nodos, el cluster tolera la caída de
**uno** sin perder capacidad de escribir/decidir (2 de 3 siguen siendo mayoría).
Es el mínimo real para HA con estos dos mecanismos de consenso.
