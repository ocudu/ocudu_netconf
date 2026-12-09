# O1/Netconf-based Configuration Service for OCUDU

All commands should work with docker/podman

## Build container

`$ docker build -t ocudu-netconf/ocudu-netconf:latest . --progress=plain`

## Run netopeer2-server as standalone container

This command has to be called from within the main directory of this repo.

Use one of the built-in configs bundled in the image:

`$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config gnb`

`$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config cu`

`$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config cucp`

`$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config cuup`

`$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config du`

`$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config ru`

On first start, the selected config also triggers the matching YANG setup script inside the container.

## Keep the running config across restarts

On stop (SIGTERM or SIGINT) the server saves its running config to
`/etc/netconf-running/o1-config.xml` and loads it on the next start, so mount a volume there
to keep it. The saved config is used only while the initial config (`--custom-config` or the
bundled one), the YANG modules and `NETCONF_CONFIG_GENERATION` are unchanged; otherwise the
server starts from the initial config. A saved config that no longer loads stops the start.

`$ docker run -it -p 830:830 -v netconf-running:/etc/netconf-running ocudu-netconf/ocudu-netconf:latest --config gnb`

## Enable NETCONF over TLS

Pass `--enable-tls` to expose a TLS endpoint on port `6513` alongside the SSH endpoint on `830` (see [Change the listen ports](#change-the-listen-ports)):

```
$ docker run -it -p 830:830 -p 6513:6513 \
    -v tls-certs:/etc/netconf-tls \
    ocudu-netconf/ocudu-netconf:latest --config gnb --enable-tls
```

The cert dir (default `/etc/netconf-tls`, override with `--tls-cert-dir <path>`) is dual-mode:

- **Empty / unprovisioned** (no `ca.crt` present): on first start the container self-signs a CA plus matching server and client certs into the dir. Useful for dev / lab / integration tests.
- **Operator-provisioned** (`ca.crt` already present): the container leaves the dir alone and uses the operator's `ca.crt` + `server.crt` + `server.key` as-is. Use this for production — mount your CA-issued material into `/etc/netconf-tls` (e.g. via a Kubernetes Secret with `readOnly: true`).

The trust model is the same in both modes: the server accepts any client cert that chains to the trusted `ca.crt`, and the cert's Common Name becomes the NETCONF username via the `cert-to-name` mapping (`map-type=common-name`). In self-signed mode those are the two auto-generated client certs; in operator-provisioned mode it's anyone holding a cert signed by your CA — provision and revoke accordingly. The name in `CLIENT_CN` (default `o1-admin`) gets full access through NACM (group `o1-admin`), unless the profile's NACM already places it in another group. Changing `CLIENT_CN` or dropping `--enable-tls` revokes that grant on the next start.

The image builds sysrepo with the NACM recovery user `nacm/recovery,unreachable` instead of `root`, so `root` is an ordinary user. No cert CN maps to that name, and the supplied configuration has no SSH user with it, so every NETCONF session is subject to NACM. Treat the name as reserved: an SSH user created with it (e.g. by `setup_ssh_user.sh`) bypasses NACM. A cert dir kept from an older image (e.g. a docker volume) can still hold a self-signed `client.crt` with `CN=root`, which now gets only the NACM defaults; the container warns at startup when `client.crt`'s CN differs from `CLIENT_CN`, and deleting the dir (e.g. `docker compose down -v`) regenerates it with `CN=o1-admin`. To recover from a NACM config that locks everyone out, edit it locally with `sysrepocfg` inside the container, which NACM does not apply to.

Self-signed mode issues two client identities:

- `client.crt` / `client.key` with `CN=o1-admin` (override with `CLIENT_CN=<name>`). Set `CLIENT_CN=mplane` to connect as the read-only `mplane-ro` group of the `ru` profile.
- `client-hybrid-odu.crt` / `client-hybrid-odu.key` with `CN=hybrid-odu` (override with `HYBRID_ODU_CN=<name>`). In the `ru` profile this user is in the `hybrid-odu` NACM group, whose rule-list in `configs/config_ru.xml` grants the hybrid-odu access of the O-RAN WG4 M-plane spec, Table 6.5-1.

No system user is needed for either name; the username only feeds NACM.

To connect from outside the container as a NETCONF client over TLS (e.g. via `ncclient.manager.connect_tls(host="localhost", port=6513, ...)` against a self-signed run), copy the auto-generated client cert + key + CA out of the running container:

```bash
mkdir -p tls
docker cp ocudu-netconf:/etc/netconf-tls/ca.crt     tls/ca.crt
docker cp ocudu-netconf:/etc/netconf-tls/client.crt tls/client.crt
docker cp ocudu-netconf:/etc/netconf-tls/client.key tls/client.key
```

For the hybrid-odu identity copy `client-hybrid-odu.crt` / `client-hybrid-odu.key` instead.

Replace `ocudu-netconf` above with the running container's name (from `docker ps`) — not the image name; under docker-compose use `docker compose cp <service>:...` instead. Point your client at `tls/client.{crt,key}` for mutual auth, with `tls/ca.crt` as the trust anchor for the server's cert.

## Change the listen ports

The SSH endpoint listens on port `830` and the TLS endpoint on `6513`. `--port <port>` and
`--tls-port <port>` change them, for example where the container shares the host's network and
those ports are taken, or where the container may not bind a port below 1024 (Kubernetes allows
that only with the `net.ipv4.ip_unprivileged_port_start` sysctl). The options apply on every
start, so a port kept in the saved running config follows them. When the server cannot open a
listen port within `NETCONF_LISTEN_TIMEOUT` seconds (default 30) of its start, for example because
the port is taken, the container stops with an error instead of running without that endpoint.

```
$ docker run -it -p 8830:8830 ocudu-netconf/ocudu-netconf:latest --config gnb --port 8830
```

## Enable NETCONF call-home

Pass `--enable-callhome <host>[:<port>]` to make the server dial a NETCONF
call-home manager (RFC 8071) at the given address (port defaults to `4334`)
alongside its normal listen endpoint — emulating an O-RU that accepts no
inbound NETCONF and calls its manager instead. The connection is persistent:
the server keeps one connection up and re-dials when it drops. Server
identity and user authentication are the same as on the listen endpoint.

```
$ docker run -it -p 830:830 ocudu-netconf/ocudu-netconf:latest --config ru --enable-callhome 172.17.0.1:4334
```

## Provision the SSH host key

Without a mounted key, each container generates an ed25519 host key on first start, at
`/etc/netconf-running/ssh_host_ed25519_key`. It is kept only as long as that directory is kept
(see above), so a container without the volume presents a new key on every start.

Mount your own key so clients can pin it. The key dir (default `/etc/netconf-ssh`, override with
`--ssh-hostkey-dir <path>`) is read on every start, and the first of `ssh_host_ed25519_key`,
`ssh_host_ecdsa_key`, `ssh_host_rsa_key` found is installed and its fingerprint logged:

```bash
ssh-keygen -t ed25519 -N "" -f ./ssh_host_ed25519_key
docker run -it -p 830:830 -v $PWD:/etc/netconf-ssh:ro \
    ocudu-netconf/ocudu-netconf:latest --config gnb

# clients verify it against this; the bracket form is needed off port 22
printf '[%s]:%s %s\n' ocudu-netconf 830 "$(cut -d' ' -f1,2 ./ssh_host_ed25519_key.pub)" > known_hosts
```

Any unencrypted encoding `ssh-keygen` writes is accepted (OpenSSH, `-m PEM`, `-m PKCS8`); an
encrypted one is refused, not prompted for. An RSA key is recorded in `known_hosts` as `ssh-rsa`
but offered as `rsa-sha2-512`/`rsa-sha2-256`, so a client that narrows the host key algorithms
to the recorded name cannot negotiate it. ed25519 and ecdsa avoid this issue. The O1 adapter
handles it from ocudu_o1_adapter!118 on; older adapters cannot verify an RSA key. Mounting one
is warned about, not refused.

Mount the key `0400`. Under Kubernetes the pod needs a `fsGroup`: the kubelet chowns the
projected Secret to `root:<fsGroup>` and widens the mode so the server (uid 1000) can read it.

## ODL compatibility (netopeer-notifications removed)

The image uninstalls netopeer2's `netopeer-notifications` module at build time, right after
netopeer2's own `setup.sh`. netopeer2 >= 2.8 uses the module to emit a `netconf-rpc-execution`
notification on the default NETCONF stream around subscription-management RPCs; OpenDaylight-based
controllers cannot parse these notifications (namespace `urn:cesnet:netopeer-notifcations`) and
abort the NETCONF mount on them. YangTools also rejects the module itself because of its
mandatory `session-type` augment (RFC 7950 section 7.17). netopeer2 skips the notifications
when the module is absent (except call-home endpoint-fail, see below), and they cannot be
filtered per subscription (CESNET/netopeer2#1789).

Consequences of the removal:

- no `netconf-rpc-execution` notifications
- no `netconf-call-home-endpoint-fail` notification; instead, each time a call-home endpoint
  exhausts its `max-attempts` (3 by default) against an unreachable manager, netopeer2 logs
  (until it includes CESNET/netopeer2#1840):
  ```
  [ERR]: LY: No module connected with the prefix "netopeer-notifications" found (prefix format JSON module names).
  [ERR]: NP: Failed to create a notification.
  ```
  With the default reconnect strategy (`max-attempts` 3, `max-wait` 5 s) that is about every
  15 s. This is harmless noise.
- no `session-type` leaf in `netconf-session-start` / `netconf-session-end`
- `ietf-netconf-notifications` itself is unaffected

If a deployment ever needs the module back, the schema stays in the image and can be
reinstalled at runtime (the server picks it up after a restart):

```
$ docker exec <container> sysrepoctl -i /usr/share/yang/modules/netopeer2/netopeer-notifications@2026-01-05.yang
```

## NETCONF SSH user with password authentication

The image ships no login: no system account has a password, so the stock keyboard-interactive
login for `root` always fails. To connect over SSH, provision a user. Setting both
`NETCONF_SSH_USERNAME` and `NETCONF_SSH_PASSWORD` (or neither) creates an ietf-ssh-server
local user (RFC 9644) with password authentication in the `default-ssh` endpoint and grants it
full NACM access (group `o1-admin`, permit-all rule). The SSH "password" method also suits
clients like OpenDaylight, which cannot do keyboard-interactive:

```
$ docker run -it -p 830:830 -e NETCONF_SSH_USERNAME=odl -e NETCONF_SSH_PASSWORD=secret ocudu-netconf/ocudu-netconf:latest --config gnb
```

The password is stored in libnetconf2's `<hashed-password>` format: a cleartext value is
hashed with SHA-512 crypt (`openssl passwd -6`) before it is stored, so neither the datastore
nor the running config exported on container stop ever contains the password; a value starting
with `$` (a crypt(3) hash, e.g. `$6$...` from `mkpasswd -m sha-512`) is used verbatim. Under
Kubernetes take the password from a Secret so it never appears in the pod spec:

```yaml
env:
  - name: NETCONF_SSH_USERNAME
    value: odl
  - name: NETCONF_SSH_PASSWORD
    valueFrom:
      secretKeyRef:
        name: netconf-ssh-credentials
        key: password
```

Notes: the user is re-applied on every start (rotate the password by changing the env and
restarting); removing the env vars removes the user and its NACM grant on the next start,
so no working login survives in the persisted running config.

## Protecting nodes from NETCONF writes

`NACM_PROTECTED_PATHS` lists data nodes that no NETCONF user may change. For each path, NACM
denies create, update and delete of the node and of everything below it. The rules sit in
the rule-list `protected-nodes`, ahead of every grant, so the `o1-admin` permit-all does not
override them. An edit that touches a protected node fails with `access-denied`, and the
datastore keeps its value. The Helm charts use this to pin the addresses that IPsec protects.

So that no user can lift the protection first, the rule-list also denies every NETCONF write
to the NACM configuration, to the NETCONF server configuration (its SSH users and TLS
cert-to-name mappings, so nobody can add a login as the NACM recovery user) and the
`<factory-reset>` RPC while the variable is set. The SSH users, the NACM users and their
grants come from the environment, so nothing needs to change them over NETCONF.

Write each path with module names as prefixes where the module changes, and without
predicates, so the rule covers every instance. Separate paths with spaces or newlines:

```
$ docker run -it -p 830:830 -e NETCONF_SSH_USERNAME=odl -e NETCONF_SSH_PASSWORD=secret \
    -e NACM_PROTECTED_PATHS='/_3gpp-common-managed-element:ManagedElement/_3gpp-nr-nrm-gnbdufunction:GNBDUFunction/_3gpp-nr-nrm-ep:EP_F1C' \
    ocudu-netconf/ocudu-netconf:latest --config du
```

The rules are applied on every start, so they follow the variable rather than the saved
running config; unsetting it removes them. The initial config and local `sysrepocfg` sessions
inside the container are not subject to NACM.

## Run with console access

`$ docker run --entrypoint /bin/bash -it -p 830:830 ocudu-netconf/ocudu-netconf:latest`

## Connect with netopeer2-client

Get shell in the ocudu-netconf container and execute, as the user from `NETCONF_SSH_USERNAME`:

```
$ netopeer2-cli
> connect --login <user>
> edit-config --target running --config=cellConfig.xml
> get-config --source=running
```

## Modify config in datastore

`$ sysrepocfg -E nano --datastore running --format xml`

## Get IP address

To be later able to add the OCUDU gNB/CU/DU as ORAN components into the SMO we need to
know the assigned IP address to the ocudu-netconf container. To do that, check the output of:

`$ docker network inspect smo_integration | grep -i ipaddress`
