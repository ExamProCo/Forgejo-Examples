## Install requirements for ansible

ansible-galaxy install -r requirements.yml

## Initialize vault

./bin/vault-ini

## Remove old volume (if you need to)

docker volume rm vsc_postgres_data
docker volume rm vsc_redis_data
docker volume rm vsc_runner_data
docker volume rm vsc_forgejo_data

## Run dev server

./bin/dev

## Setup admin user

Attach shell for the forgejo

``sh
su git
forgejo admin user create --admin --username andrew --email andrew@exampro.co --password Testing123456
```
## Add runner toke

```sh
./bin/vault-edit
```
DoLU3dU78FmHbBDMyhnt0a08Y8oWufwpG3mwxwCY

# Prod Setup

Create the server

./bin/boostrap
./bin/vault-init prod
ansible-playbook playbooks/setup-context.yml -e "instance_public_ip=5.161.176.149"   
./bin/deploy

docker context use heternzer
docker stack rm vsc