# -*- mode: ruby -*-
# Labo : un reverse proxy HTTPS (seule entrée), N serveurs web PHP, une base MariaDB.
# Contraintes du sujet respectées : Debian, 1 vCPU, au plus 2 Go de RAM et 8 Go de disque par VM.
#
#   cp lab.env.example lab.env && ./tls/gen-certs.sh && vagrant up
#   puis https://app.lab.example:8443 (nom à déclarer dans /etc/hosts vers 127.0.0.1)
#
# Adressage fictif. La box vient de packer/ ("lab/debian12") ; à défaut, debian/bookworm64.

def load_env(path)
  return {} unless File.exist?(path)
  File.readlines(path).each_with_object({}) do |line, env|
    line = line.strip
    next if line.empty? || line.start_with?("#")
    key, value = line.split("=", 2)
    env[key] = value
  end
end

ENV_FILE = File.join(__dir__, "lab.env")
LAB = load_env(ENV_FILE)
abort "lab.env manquant : cp lab.env.example lab.env" if LAB.empty?

NET       = "10.30.0"
DB_IP     = "#{NET}.30"
PROXY_IP  = "#{NET}.10"
WEB_NODES = Integer(LAB.fetch("WEB_NODES", "2"))
WEB_IPS   = (1..WEB_NODES).map { |i| "#{NET}.#{20 + i}" }
BOX       = ENV.fetch("LAB_BOX", "lab/debian12")

Vagrant.configure("2") do |config|
  config.vm.box = BOX
  config.vm.box_check_update = false
  config.vm.provider "virtualbox" do |vb|
    vb.cpus = 1
    vb.memory = 1024
    vb.linked_clone = true
  end
  config.vm.provision "common", type: "shell", path: "provision/common.sh"

  common_env = LAB.merge("DB_IP" => DB_IP, "PROXY_IP" => PROXY_IP,
                         "WEB_IPS" => WEB_IPS.join(" "), "LAB_NET" => "#{NET}.0/24")

  # Base de données : réseau privé seulement
  config.vm.define "db" do |db|
    db.vm.hostname = "db"
    db.vm.network "private_network", ip: DB_IP
    db.vm.provision "db", type: "shell", path: "provision/db.sh", env: common_env
  end

  # Serveurs web : Apache + PHP, joignables seulement depuis le proxy
  WEB_IPS.each_with_index do |ip, i|
    config.vm.define "web#{i + 1}" do |web|
      web.vm.hostname = "web#{i + 1}"
      web.vm.network "private_network", ip: ip
      web.vm.provision "web", type: "shell", path: "provision/web.sh",
        env: common_env.merge("WEB_IP" => ip, "WEB_NAME" => "web#{i + 1}")
    end
  end

  # Reverse proxy Nginx : la seule VM exposée (ports 80 et 443 redirigés vers l'hôte)
  config.vm.define "proxy", primary: true do |proxy|
    proxy.vm.hostname = "proxy"
    proxy.vm.network "private_network", ip: PROXY_IP
    proxy.vm.network "forwarded_port", guest: 80, host: 8080, host_ip: "127.0.0.1"
    proxy.vm.network "forwarded_port", guest: 443, host: 8443, host_ip: "127.0.0.1"
    proxy.vm.provision "proxy", type: "shell", path: "provision/proxy.sh", env: common_env
  end
end
