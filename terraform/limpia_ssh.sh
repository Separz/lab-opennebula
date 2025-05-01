ssh-keygen -f "/home/amellado/.ssh/known_hosts" -R "192.168.122.101"
ssh-keygen -f "/home/amellado/.ssh/known_hosts" -R "192.168.122.102"
ssh-keygen -f "/home/amellado/.ssh/known_hosts" -R "192.168.122.103"

ssh -o StrictHostKeyChecking=no 192.168.122.101 'echo SSH exitoso'
ssh -o StrictHostKeyChecking=no 192.168.122.102 'echo SSH exitoso'
ssh -o StrictHostKeyChecking=no 192.168.122.103 'echo SSH exitoso'
