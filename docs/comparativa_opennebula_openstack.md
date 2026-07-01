# Comparativa: OpenNebula vs OpenStack (DevStack)

Este documento responde a las preguntas guía de la evaluación, apoyándose en la
experiencia concreta de desplegar OpenNebula en HA (este proyecto) y OpenStack
vía DevStack (evaluación de la semana anterior).

## 1. ¿Qué diferencias observas entre OpenNebula y OpenStack (DevStack)?

| Aspecto | OpenNebula | OpenStack (DevStack) |
|---|---|---|
| Arquitectura | Un demonio central (`oned`) + drivers (IM/VMM/TM) por hipervisor | Conjunto de microservicios independientes (Nova, Neutron, Cinder, Glance, Keystone, Horizon...) que se comunican por API REST y un bus de mensajes (RabbitMQ) |
| Base de datos | Una sola base (MySQL/MariaDB, aquí replicada con Galera) compartida por `oned` | Una base de datos **por servicio** (nova, neutron, cinder, keystone, etc.) |
| Instalación | Paquetes `.deb`/`.rpm` nativos, pocos servicios systemd (`opennebula`, `opennebula-sunstone`, `opennebula-fireedge`, `opennebula-gate`, `opennebula-flow`) | DevStack clona repos de cada proyecto y los instala en un entorno Python/virtualenv; en producción se usa Kolla-Ansible/TripleO, mucho más pesado |
| Redes | Modelos simples: `bridge`, `802.1Q`, `vxlan` definidos como plantillas de texto (ver `ansible/roles/create_networks/files/*.net`) | Neutron implementa un modelo SDN completo (routers virtuales, floating IPs, security groups, ML2 plugins) |
| Alta disponibilidad | Nativa desde el core: protocolo **RAFT** entre 3+ `oned`, con `RAFT_LEADER_HOOK`/`RAFT_FOLLOWER_HOOK` moviendo una VIP automáticamente (implementado en este proyecto, ver `ansible/roles/controlplane/tasks/ha.yml`) | No es nativa de un solo servicio: hay que dar HA a cada componente por separado (Galera/MySQL, RabbitMQ en cluster, Neutron agents activos-pasivos, HAProxy + Pacemaker delante de todo) |
| Almacenamiento | Datastores conectables (`ceph`, `fs`, `lvm`) definidos con plantillas simples (`onedatastore create`) | Cinder abstrae backends de bloque, Glance las imágenes, Swift objetos — tres servicios distintos con sus propias APIs |

## 2. ¿Cómo se gestiona la infraestructura en cada plataforma?

- **OpenNebula**: administración centralizada vía CLI (`onehost`, `onevm`, `onevnet`,
  `onedatastore`, `onezone`) o Sunstone (UI web). En este proyecto toda la
  configuración vive en roles de Ansible idempotentes (`ansible/roles/*`) que
  instalan paquetes, configuran `/etc/one/oned.conf` y registran recursos —
  el estado deseado está en el código, no en clicks manuales.
- **OpenStack**: cada servicio se gestiona con su propio cliente (`openstack
  server`, `openstack network`, `openstack volume`...) unificados bajo el
  cliente unificado `openstack`, pero por debajo hay una llamada API distinta
  por servicio, con su propio scheduler, su propia cola de mensajes y su
  propia base de datos. La gestión de identidad (Keystone) es un servicio
  aparte del que dependen todos los demás.

## 3. ¿Cuál te parece más compleja y por qué?

OpenStack es sustancialmente más compleja operacionalmente:

- Más piezas móviles (10+ servicios vs. ~5 demonios de OpenNebula) que pueden
  fallar independientemente y que hay que versionar en conjunto.
- Requiere un bus de mensajes (RabbitMQ) y bases de datos por servicio, lo
  que multiplica los puntos de fallo a cubrir para HA real.
- La curva de aprendizaje de Neutron (redes virtuales, routers, floating IPs)
  es notablemente mayor que la de las plantillas de red de OpenNebula.

OpenNebula es más simple de instalar y depurar (como demuestra este mismo
proyecto: instalación reproducible con ~10 roles de Ansible), pero esa
simplicidad tiene contrapartida: menos flexibilidad para redes multi-tenant
complejas y un ecosistema de plugins/backends más chico que el de OpenStack.

## 4. ¿Qué ventajas o limitaciones identificas en cada solución?

**OpenNebula**
- Ventajas: instalación y operación más simples; HA nativa vía RAFT sin
  herramientas externas; footprint de recursos bajo (viable en los 3 nodos
  de 8GB RAM usados aquí); curva de aprendizaje corta.
- Limitaciones: comunidad y ecosistema de integraciones más pequeño;
  funcionalidades de redes avanzadas (SDN completo, LBaaS, FWaaS) más
  limitadas o manuales.

**OpenStack**
- Ventajas: estándar de facto en la industria para nubes privadas grandes;
  ecosistema enorme de plugins (Neutron ML2, Cinder drivers); mejor soporte
  multi-tenant y de redes complejas; gran comunidad y documentación.
- Limitaciones: complejidad operativa alta; HA real requiere herramientas
  externas (Pacemaker, HAProxy, Galera) coordinadas manualmente; consumo de
  recursos mucho mayor incluso en modo "todo en uno" (DevStack).

## 5. ¿En qué escenario usarías una u otra?

- **OpenNebula**: labs, PyMEs, entornos académicos, o cualquier caso donde se
  necesite una nube privada funcional rápido con equipo reducido — exactamente
  el escenario de este proyecto (3 nodos, un solo curso de infraestructura).
  También tiene buen encaje como capa de gestión sobre infraestructura ya
  existente (edge computing, "on-prem to cloud bursting").
- **OpenStack**: proveedores de nube privada/telco a gran escala, con equipos
  de operación dedicados, necesidad de multi-tenancy estricta y redes SDN
  avanzadas, y presupuesto para la complejidad operativa que exige.

## Evidencia de esta implementación

Este proyecto despliega un cluster OpenNebula real de 3 nodos en HA (Galera +
Ceph + RAFT) — ver `docs/arquitectura.md` para el diagrama y
`docs/demo_presentacion.md` para el guion de demo con salidas reales
capturadas del cluster en funcionamiento.
