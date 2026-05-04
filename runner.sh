curl -O https://code.forgejo.org/forgejo/runner/releases/download/v12.10.0/forgejo-runner-12.10.0-linux-amd64
sudo cp forgejo-runner-12.10.0-linux-amd64 /usr/local/bin/forgejo-runner
sudo chmod 755 /usr/local/bin/forgejo-runner

# Check it works
forgejo-runner --version

## add user
useradd --create-home runner




sudo apt update
sudo apt install -y docker.io git
sudo systemctl enable --now docker

sudo usermod -aG docker runner

sudo mkdir -p /home/runner
sudo chown -R runner:runner /home/runner

sudo su - runner

# make sure you are the runner user.
forgejo-runner generate-config > /home/runner/runner-config.yml
vi /home/runner/runner-config.yml

# in the UI go and creat a new runner and paste in server config into runner-config.yml
# /settings/actions/runners/new

## run it one off
forgejo-runner daemon -c runner-config.yml

sudo wget -O /etc/systemd/system/forgejo-runner.service \
  https://code.forgejo.org/forgejo/runner/raw/branch/main/contrib/forgejo-runner.service

sudo systemctl daemon-reload
sudo systemctl enable forgejo-runner.service
sudo systemctl start forgejo-runner.service
sudo systemctl status forgejo-runner.service


labels:
  - "docker:docker://node:22-bookworm"
  - "ubuntu-latest:docker://ubuntu:22.04"

  runs-on: docker