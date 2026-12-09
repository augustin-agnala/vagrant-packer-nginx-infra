# Box Vagrant Debian 12 minimale pour le labo (VirtualBox).
#   packer init . && packer build .
#   vagrant box add --name lab/debian12 output/debian12.box
#
# Le compte vagrant/vagrant et la clé publique « insecure » de Vagrant sont la
# convention des box Vagrant : Vagrant remplace la clé au premier démarrage.

packer {
  required_plugins {
    virtualbox = {
      source  = "github.com/hashicorp/virtualbox"
      version = "~> 1.1"
    }
    vagrant = {
      source  = "github.com/hashicorp/vagrant"
      version = "~> 1.1"
    }
  }
}

variable "debian_version" {
  type    = string
  default = "12.8.0"
}

variable "cpus" {
  type    = number
  default = 1
}

variable "memory" {
  type    = number
  default = 1024
}

# Limite du sujet : 8 Go de disque par VM
variable "disk_size" {
  type    = number
  default = 8192
}

variable "ssh_username" {
  type    = string
  default = "vagrant"
}

variable "ssh_password" {
  type      = string
  default   = "vagrant"
  sensitive = true
}

variable "headless" {
  type    = bool
  default = true
}

locals {
  iso_base = "https://cdimage.debian.org/mirror/cdimage/archive/${var.debian_version}/amd64/iso-cd"
}

source "virtualbox-iso" "debian12" {
  guest_os_type        = "Debian_64"
  iso_url              = "${local.iso_base}/debian-${var.debian_version}-amd64-netinst.iso"
  iso_checksum         = "file:${local.iso_base}/SHA256SUMS"
  cpus                 = var.cpus
  memory               = var.memory
  disk_size            = var.disk_size
  hard_drive_interface = "sata"
  headless             = var.headless
  http_directory       = "http"
  boot_wait            = "5s"
  boot_command = [
    "<esc><wait>",
    "auto preseed/url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "debian-installer=fr_FR.UTF-8 locale=fr_FR.UTF-8 keymap=fr ",
    "netcfg/get_hostname=debian12 netcfg/get_domain=lab.example ",
    "<enter>"
  ]
  ssh_username            = var.ssh_username
  ssh_password            = var.ssh_password
  ssh_timeout             = "30m"
  shutdown_command        = "echo '${var.ssh_password}' | sudo -S /sbin/shutdown -hP now"
  guest_additions_mode    = "upload"
  guest_additions_path    = "VBoxGuestAdditions.iso"
  virtualbox_version_file = ".vbox_version"
  vm_name                 = "debian12-lab"
}

build {
  sources = ["source.virtualbox-iso.debian12"]

  provisioner "shell" {
    execute_command = "echo '${var.ssh_password}' | {{ .Vars }} sudo -S -E bash '{{ .Path }}'"
    scripts = [
      "scripts/base.sh",
      "scripts/vagrant.sh",
      "scripts/guest-additions.sh",
      "scripts/cleanup.sh",
    ]
  }

  post-processor "vagrant" {
    output              = "output/debian12.box"
    compression_level   = 9
    keep_input_artifact = false
  }
}
