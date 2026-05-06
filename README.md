## Install requirements for ansible

ansible-galaxy install -r requirements.yml

## Initialize vault

./bin/vault-ini

## Remove old volume (if you need to)

docker volume rm vsc_postgres_data

## Run dev server

./bin/dev

## Setup admin user

Attach shell for the forgejo

``sh
su git
forgejo admin user create --admin --username andrew --email andrew@exampro.co --password Testing123456
```
