# terraform/nodos — Provisión de los 3 nodos OpenNebula (KVM/libvirt)

Crea las 3 VMs (`onenodo1`, `onenodo2`, `onenodo3`) que luego configura Ansible
(`../../ansible/site.yml`) como cluster OpenNebula HA con Galera y Ceph.

## Prerrequisitos en el hipervisor

* KVM/libvirt instalado y el módulo `kvm` cargado (`lsmod | grep -i kvm`).
* `security_driver = "none"` en `/etc/libvirt/qemu.conf` (o ajustar permisos según tu distro).
* Un storage pool de libvirt llamado **`pool`** (coincide con lo que usa `main.tf`):

  ```bash
  sudo mkdir -p /ruta/a/tu/pool
  sudo virsh pool-define-as --name pool --type dir --target /ruta/a/tu/pool
  sudo virsh pool-start pool
  sudo virsh pool-autostart pool
  ```

* Las redes libvirt `manage` (172.16.25.0/24, NAT) y `netstack` (172.24.4.0/24, aislada)
  definidas desde `../manage.xml` y `../netstack.xml`:

  ```bash
  virsh net-define ../manage.xml   && virsh net-start manage   && virsh net-autostart manage
  virsh net-define ../netstack.xml && virsh net-start netstack && virsh net-autostart netstack
  ```

* La imagen cloud de Ubuntu Jammy descargada:

  ```bash
  wget -O /ruta/a/tus/images/jammy-server-cloudimg-amd64.img \
    https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img
  ```

* Un par de llaves SSH local en `~/.ssh/id_ed25519(.pub)` — su clave pública se inyecta
  vía cloud-init en el usuario `foo` de cada nodo (debe coincidir con
  `ansible_user` en `../../ansible/inventory.yml`).

## Configuración

Copiar `terraform.tfvars.example` a `terraform.tfvars` y ajustar `path_to_image`
a la ruta local donde descargaste la imagen:

```bash
cp terraform.tfvars.example terraform.tfvars
```

## Uso

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

El `null_resource.resize_volume` usa `virsh vol-resize` (no `qemu-img` directo) para
que el redimensionado del disco pase por libvirtd y no choque con permisos de archivo.

## Verificar

```bash
virsh list --all
virsh domifaddr onenodo1
```

Las IPs son estáticas (definidas en `config/network_config{1,2,3}.cfg`): `172.16.25.11-13`.

## Limpiar

```bash
./limpia.sh   # terraform destroy + limpieza de estado local
```
