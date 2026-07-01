# Proyecto: Cluster OpenNebula en Alta Disponibilidad con Ceph y Galera

## Introducción

Este documento describe un proyecto teórico-práctico de implementación de una infraestructura de nube privada basada en OpenNebula en alta disponibilidad (HA), utilizando Ceph como sistema de almacenamiento distribuido y Galera como motor de base de datos MySQL/MariaDB replicado. El objetivo es crear una arquitectura IaaS altamente disponible, completamente automatizada con Ansible y Terraform, desplegada sobre entornos KVM virtualizados.

## Propósito del Proyecto

- Desarrollar un clúster OpenNebula HA que combine plano de control y plano de cálculo.
- Usar Ceph como almacenamiento compartido replicado y Galera como base de datos distribuida.
- Automatizar completamente el despliegue con Ansible, estructurado en roles reutilizables.
- Validar una arquitectura escalable, documentada, y replicable para formación o implementación real.

## Componentes Principales

1. **OpenNebula**: como motor de nube IaaS.
2. **Galera Cluster**: para alta disponibilidad de la base de datos.
3. **Ceph**: para almacenamiento distribuido (backend de volú;menes).
4. **Ansible**: para automatización y configuración por roles.
5. **Terraform**: para construcción y destrucción de las VMs del entorno de prueba.
6. **Proxmox/KVM**: como hipervisores de simulación de los nodos.

## Estructura del Proyecto

El proyecto está organizado en roles de Ansible (`ansible/roles/`):

- `add_openvswitch`: instala Open vSwitch y lo integra a la interfaz de red overlay
- `configure_hosts`: configuración inicial de red y /etc/hosts
- `ssh_keys`: generación y distribución de llaves SSH root entre nodos
- `galera`: instalación y configuración del clúster Galera
- `ceph`: despliegue de Ceph (cephadm), bootstrap, join, OSDs y dashboard
- `controlplane`: instalación del plano de control OpenNebula y HA (RAFT + VIP)
- `create_networks`: creación de las redes virtuales de OpenNebula (bridge/vxlan)
- `computeplane`: registro de hipervisores y entorno KVM
- `create_storage`: creación del storage backend en Ceph y secret en libvirt
- `vm_ha_hooks`: hooks de recuperación automática de VMs ante fallo de host

Ver también `docs/arquitectura.md` (diagrama de la arquitectura desplegada),
`docs/demo_presentacion.md` (guion de demo con salidas reales) y
`docs/comparativa_opennebula_openstack.md` (comparativa con OpenStack/DevStack).

## Flujo de Configuración Automatizada

1. **Creación de VMs**: Terraform define los nodos `onenodo1`, `onenodo2`, y `onenodo3`.

2. **Configuración de red y /etc/hosts**: Ansible agrega IPs, nombres y llaves SSH.

3. **Instalación y configuración de Galera**:
   - Se instala y detiene MariaDB.
   - Se inicia el primer nodo con `galera_new_cluster`.
   - Los otros se unen y se valida el clú;ster con `SHOW STATUS LIKE 'wsrep_cluster_size'`.

4. **Instalación de Ceph**:
   - Bootstrap desde `onenodo1`, join de los otros.
   - OSDs agregados manualmente o automatizados luego.

5. **Despliegue de OpenNebula**:
   - Instalación de paquetes, configuración de base de datos con Galera.
   - Sincronización de `oneadmin` y su clave `one_auth` entre nodos.
   - Modificación de `oned.conf` con SERVER_ID y zona federada.
   - Inclusión de los hooks de RAFT para VIP.

6. **Alta disponibilidad**:
   - Se registra cada nodo con `onezone server-add`.
   - Se define VIP y RAFT_HOOK para failover.

7. **Entorno de hipervisores**:
   - Instalación de `opennebula-node` y configuración de libvirt.
   - Copia del directorio `.ssh` de oneadmin entre nodos.
   - Registro de cada host con `onehost create`.

8. **Creación del backend de almacenamiento en Ceph**:
   - Creación del pool `one`, habilitación de RBD.
   - Generación de cliente `client.libvirt` y su key.
   - Definición del `secret.xml` y registro en libvirt.
   - Asociación del secret con su valor codificado.
   - Creación de datastores `ceph_system` e `image.ds` en OpenNebula.

## Reflexiones Teóricas

- La arquitectura IaaS debe distinguir entre **plano de control** (OpenNebula, Galera, Ceph monitor) y **plano de cálculo** (KVM/libvirt).
- La replicación y consenso en HA requiere un mínimo de 3 nodos (RAFT, quorum, Galera).
- La clave está en estandarizar la configuración de cada nodo, evitando valores hardcodeados.
- La sincronización SSH no debe usar `StrictHostKeyChecking no` si se privilegia seguridad.
- La modularidad en Ansible permite escalar, probar, y reconfigurar fácilmente cada componente.

## Consideraciones Finales

- El uso de `shell` en lugar de `command` en tareas críticas permite interpretación de variables, redirecciones y comandos complejos como `virsh`.
- La generación y distribución de secretos y llaves en Ceph es un proceso que puede automatizarse completamente con `scp`, `rsync`, o `copy` con `remote_src: true`.
- La prueba de `virsh secret-list` es fundamental para validar la correcta definición del UUID del secreto.
- La limpieza de errores previos (`secret-undefine`) puede ayudar a idempotencia.

## Conclusión

Este proyecto es el resultado de un proceso de prueba, error, y validación detallada. Cada componente fue diseñado con el objetivo de lograr una infraestructura IaaS confiable, reproducible y segura, usando exclusivamente herramientas libres. El enfoque teórico-práctico garantiza no solo que el sistema funcione, sino que además pueda comprenderse, adaptarse y evolucionar.
