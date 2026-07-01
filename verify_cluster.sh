#!/usr/bin/env bash
# Verifica el estado del cluster OpenNebula HA (Galera + Ceph + OpenNebula/RAFT).
# Uso: ./verify_cluster.sh
set -uo pipefail

SSH_USER=foo
# name -> ip, debe coincidir con ansible/inventory.yml
declare -A NODES=( [onenodo1]=172.16.25.11 [onenodo2]=172.16.25.12 [onenodo3]=172.16.25.13 )
LEADER_IP=${NODES[onenodo1]}
VIP=172.16.25.250

GALERA_PW="$(grep galera_root_password ansible/group_vars/servers.yml | cut -d'"' -f2)"

section() { echo; echo "=== $1 ==="; }
remote() { ssh -o ConnectTimeout=5 "${SSH_USER}@$1" "$2"; }

section "OpenNebula: zona y RAFT"
remote "$LEADER_IP" "sudo runuser -u oneadmin -- onezone show 0"

section "OpenNebula: hosts (hipervisores KVM)"
remote "$LEADER_IP" "sudo runuser -u oneadmin -- onehost list"

section "OpenNebula: redes virtuales"
remote "$LEADER_IP" "sudo runuser -u oneadmin -- onevnet list"

section "OpenNebula: datastores"
remote "$LEADER_IP" "sudo runuser -u oneadmin -- onedatastore list"

section "Galera: tamaño y estado del cluster"
remote "$LEADER_IP" "sudo mysql -uroot -p'$GALERA_PW' -e \"SHOW STATUS LIKE 'wsrep_cluster_size'; SHOW STATUS LIKE 'wsrep_cluster_status'; SHOW STATUS LIKE 'wsrep_ready';\"" 2>/dev/null

section "Ceph: salud del cluster"
remote "$LEADER_IP" "sudo ceph -s"

section "VIP ($VIP) - failover address"
for name in "${!NODES[@]}"; do
  ip=${NODES[$name]}
  if remote "$ip" "ip addr show dev br0 2>/dev/null | grep -q $VIP"; then
    echo "VIP activo en $name ($ip)"
  fi
done
