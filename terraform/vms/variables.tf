variable "one_endpoint" {
  description = "Endpoint XML-RPC del zone leader / VIP de OpenNebula"
  default     = "http://172.16.25.250:2633/RPC2"
}

variable "one_username" {
  description = "Usuario de OpenNebula"
  default     = "oneadmin"
}

variable "one_password" {
  description = "Password de oneadmin (ver /var/lib/one/.one/one_auth en el cluster)"
  type        = string
  sensitive   = true
}

variable "ssh_public_key_path" {
  description = "Ruta a la llave pública SSH local a inyectar en las plantillas de VM"
  default     = "~/.ssh/id_ed25519.pub"
}
