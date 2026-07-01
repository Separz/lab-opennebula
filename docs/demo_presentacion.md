# Guion de demo para la presentación

Checklist de comandos a correr en vivo frente al docente, con la salida real
que produjo este cluster durante el despliegue (para referencia — la salida
en vivo variará levemente en tiempos/IDs).

Ejecutar todo desde la máquina operadora (donde está este repo), o por SSH
directo a `foo@172.16.25.11`.

## 0. Chequeo rápido de todo (script incluido)

```bash
./verify_cluster.sh
```

Corre en un solo comando: estado de zona/RAFT, hosts, redes, datastores,
tamaño del cluster Galera, salud de Ceph y ubicación de la VIP.

## 1. Mostrar los 3 nodos como hipervisores activos

```bash
ssh foo@172.16.25.11 "sudo runuser -u oneadmin -- onehost list"
```

```
  ID NAME            CLUSTER    TVM      ALLOCATED_CPU      ALLOCATED_MEM STAT
   2 onenodo3        default      0       0 / 200 (0%)     0K / 7.8G (0%) on
   1 onenodo2        default      0       0 / 200 (0%)     0K / 7.8G (0%) on
   0 onenodo1        default      0       0 / 200 (0%)     0K / 7.8G (0%) on
```

## 2. Mostrar la zona federada y el líder RAFT actual

```bash
ssh foo@172.16.25.11 "sudo runuser -u oneadmin -- onezone show 0"
```

```
ZONE SERVERS
ID NAME            ENDPOINT
 0 onenodo1        http://172.16.25.11:2633/RPC2
 1 onenodo2        http://172.16.25.12:2633/RPC2
 2 onenodo3        http://172.16.25.13:2633/RPC2

HA & FEDERATION SYNC STATUS
ID NAME            STATE      TERM       INDEX      COMMIT     VOTE  FED_INDEX
 0 onenodo1        follower   14         524        524        0     -1
 1 onenodo2        follower   14         524        524        -1    -1
 2 onenodo3        follower   14         524        524        0     -1
```

## 3. Mostrar Galera (3 nodos, escritura síncrona)

```bash
ssh foo@172.16.25.11 "sudo mysql -uroot -p\$GALERA_PW -e \"SHOW STATUS LIKE 'wsrep_cluster_size'; SHOW STATUS LIKE 'wsrep_ready';\""
```

```
wsrep_cluster_size   3
wsrep_ready          ON
```

## 4. Mostrar Ceph (almacenamiento distribuido)

```bash
ssh foo@172.16.25.11 "sudo ceph -s"
```

```
  cluster:
    health: HEALTH_OK
  services:
    mon: 3 daemons, quorum onenodo1,onenodo3,onenodo2
    mgr: onenodo1.qhmbcs(active), standbys: onenodo3.iuqjul
    osd: 6 osds: 6 up, 6 in
```

## 5. Demo de failover HA (la parte más importante)

Identificar quién es el líder actual (paso 2), y apagarle OpenNebula:

```bash
ssh foo@172.16.25.12 "sudo systemctl stop opennebula opennebula-sunstone opennebula-fireedge opennebula-gate opennebula-flow"
```

Esperar ~10s y volver a mostrar el estado RAFT **desde otro nodo**:

```bash
ssh foo@172.16.25.11 "sudo runuser -u oneadmin -- onezone show 0"
```

Resultado observado en este despliegue — nuevo líder electo automáticamente
(el `TERM` sube de 13 a 14) y el nodo caído queda en `error`:

```
ID NAME            STATE      TERM
 0 onenodo1        leader     14
 1 onenodo2        error      -
 2 onenodo3        follower   14
```

Mostrar que la VIP migró junto con el liderazgo:

```bash
ssh foo@172.16.25.11 "ip addr show dev br0 | grep 172.16.25.250"
```

Restaurar el nodo caído y confirmar que vuelve a unirse como follower:

```bash
ssh foo@172.16.25.12 "sudo systemctl start opennebula opennebula-sunstone opennebula-fireedge opennebula-gate opennebula-flow"
```

## 6. Demo de aprovisionamiento IaaS (Terraform hablando con OpenNebula)

Desde `terraform/vms/`:

```bash
terraform apply
```

Esto crea (si no existen) una imagen Alpine importada del marketplace de
OpenNebula, una plantilla de VM, y 2 VMs de usuario. Verificar:

```bash
ssh foo@172.16.25.11 "sudo runuser -u oneadmin -- onevm list"
```

```
  ID USER     GROUP    NAME            STAT  CPU     MEM HOST
   1 oneadmin oneadmin terravm-0       runn  0.3    256M onenodo2
   0 oneadmin oneadmin terravm-1       runn  0.3    256M onenodo3
```

Esto demuestra el ciclo completo: Terraform (IaC) → API de OpenNebula →
scheduler → KVM en un hipervisor → disco respaldado por Ceph.

## Preguntas que puede hacer el docente (ver también `comparativa_opennebula_openstack.md`)

- **¿Qué pasa si cae un segundo nodo?** Con solo 1 nodo vivo no hay quórum
  (ni RAFT ni Galera lo tienen con 1/3): OpenNebula deja de aceptar
  escrituras y Galera se pone en modo no-primario. Es la razón por la que se
  usan 3 nodos como mínimo.
- **¿Por qué la contraseña del dashboard de Ceph cambia cada vez que se
  corre Ansible?** El rol `ceph/tasks/dashboard.yml` genera una password
  aleatoria en cada ejecución por diseño (ver `ansible/roles/ceph/tasks/dashboard.yml`).
- **¿Cómo se recupera Galera si los 3 nodos se caen a la vez?** Hay que
  bootstrapear manualmente desde el nodo con el `seqno` más alto en
  `/var/lib/mysql/grastate.dat` (marcando `safe_to_bootstrap: 1`) y luego
  arrancar los demás normalmente — se hizo exactamente esto durante el
  desarrollo de este proyecto.
