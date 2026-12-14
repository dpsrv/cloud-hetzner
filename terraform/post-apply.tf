locals {
  user_data_init = { for i in range(var.HCLOUD_SERVER_COUNT) : tostring(i) => templatefile("user_data.fedora44", {
    DPSRV_DOMAIN          = "dpsrv.me"
    DPSRV_REGION          = "hc-${data.hcloud_location.current.name}"
    DPSRV_NODE            = i + 1
    HCLOUD_VOLUME_DATA_ID = hcloud_volume.dpsrv-data[i].id
  }) }
}

resource "terraform_data" "post-apply" {
  count = var.HCLOUD_SERVER_COUNT

  triggers_replace = [
    hcloud_server.dpsrv[count.index].id,
    sha256(local.user_data_init[count.index])
  ]

  provisioner "local-exec" {
    command = <<-EOT
		set -x
		ip=${hcloud_server.dpsrv[count.index].ipv4_address}
		user=root
		ssh_opts="-o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no -o ConnectTimeout=10"
		while ! ssh $ssh_opts $user@$ip "mkdir -p .config/git .docker"; do
			echo "Waiting for $ip to become available"
			sleep 2
		done

		if timeout 5 docker-credential-osxkeychain get <<< "https://index.docker.io/v1/" 2>/dev/null | jq -e -r '{auths: {"https://index.docker.io/v1/": {auth: (.Username + ":" + .Secret | @base64)}}}' 2>/dev/null | ssh $ssh_opts $user@$ip "cat > .docker/config.json"; then
			echo "Docker credentials copied from keychain"
		elif [ -f ~/.docker/config.json ]; then
			scp $ssh_opts ~/.docker/config.json $user@$ip:.docker/config.json
		fi

		scp $ssh_opts ~/.git-credentials $user@$ip:.git-credentials
		scp $ssh_opts ~/.gitconfig $user@$ip:.gitconfig
		scp $ssh_opts ~/.config/git/openssl-* $user@$ip:.config/git/

		echo '${base64encode(local.user_data_init[count.index])}' | ssh $ssh_opts $user@$ip "base64 -d > /tmp/cloud-init-user-data; chmod u+x /tmp/cloud-init-user-data; nohup /tmp/cloud-init-user-data > /tmp/cloud-init-user-data.log 2>&1 < /dev/null &"
	EOT
  }

  depends_on = [
    hcloud_server.dpsrv,
    hcloud_volume_attachment.dpsrv-data,
    hcloud_floating_ip_assignment.dpsrv
  ]
}
