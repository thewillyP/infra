# infra

One page of buttons that starts and stops things in different places.

Jenkins runs in Docker on the laptop and only holds the buttons. The laptop helper, a container next to it, does the
work. For Torch it logs in to a second helper that runs there as a Slurm job. Jenkins opens on this computer only.

| what | where |
|---|---|
| `python-devenv` | `laptop` |

## Start it

This needs only Docker, for example `colima start --cpu 4 --memory 8`. In this folder, create a password once:

```
echo "JENKINS_ADMIN_PASSWORD=$(openssl rand -hex 16)" > .env
```

Then start Jenkins and the helper for the laptop:

```
docker compose up --build --detach
```

Both run in the background and start again by themselves whenever Docker starts. `docker compose down` stops
them. If a button waits forever, `docker compose logs laptop` shows what the helper is doing.

The helper controls Docker on this computer and can read `~/.ssh`.

## Press a button

Type `localhost:8245` into the browser and log in as `admin` with the password from `.env`. Choose `deploy`, then
`Build with Parameters`, then what, where and start or stop.

`python-devenv` on the laptop:

- Log in with `ssh -p 2001 root@localhost`. The button copies the public keys from `~/.ssh` into the container.
- `~/dev` appears as `/root/dev`. The home folder is kept in the Docker volume `python-devenv-home`.
- Anything outside these two folders is gone after stop.

## Start the helper on Torch

Torch wants the VPN and a Microsoft login. The helper on Torch joins Tailscale, so only starting it needs these two.
It runs for a week, then start it again.

1. Turn on the VPN and Tailscale. `ssh torch` must be set up in `~/.ssh/config`.
2. Choose `start-torch-helper`, then `Build Now`, and open the `Console Output` of the new build.
3. Open the Microsoft link it shows, type the PIN and log in. Then click `I logged in`.
4. The first time, a Tailscale link appears as well. Open it and log in.
5. Turn the VPN off when it says so. The build turns green once the laptop reaches the helper over Tailscale.

If the last step takes long, restart Tailscale: `tailscale down`, then `tailscale up`.

The helper runs an SSH server in the `python-devenv` container, with `~/.ssh` from Torch. It accepts the keys in
`~/.ssh/authorized_keys` there, so a key of the `torch` entry in `~/.ssh/config` must be in that file. From the
container, `ssh $(hostname)` reaches the Torch machine itself, where Slurm works.

On Torch, everything is in `~/.torch-helper`, and `~/.torch-helper/log` shows what the helper is doing.

## Change something

The buttons are in `jenkins/jobs.groovy`. What they do is in `jenkins/deploy.groovy` and `jenkins/torch-helper.groovy`.
The part that runs on Torch is in `helper/torch`. After a change, run `docker compose up --build --detach` again.
