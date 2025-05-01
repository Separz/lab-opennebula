#!/bin/bash

NODO1=172.16.25.11
NODO2=172.16.25.12
NODO3=172.16.25.13

for host in $NODO1 $NODO2 $NODO3; do
	ssh-keygen -f "$HOME/.ssh/known_hosts" -R $host
	ssh -o StrictHostKeyChecking=no $host 'echo Reset SSH NODO1 exitoso'
done
