resource "hcloud_server" "dpsrv" {
  count = var.HCLOUD_SERVER_COUNT
  name  = "hc-${data.hcloud_location.current.name}-${count.index + 1}"
  image = "fedora-44"

  #allow_deprecated_images = true

  server_type  = var.HCLOUD_SERVER_TYPE
  location     = data.hcloud_location.current.name
  ssh_keys     = [hcloud_ssh_key.dpsrv.id]
  firewall_ids = [hcloud_firewall.dpsrv.id]

  # provider does not read location back into state, which forces a perpetual replace
  lifecycle {
    ignore_changes = [location]
  }
}
