# infra

One page of buttons that starts and stops things in different places.

Jenkins runs in Docker on the laptop and only holds the buttons. In each place a helper does the work: it connects to
Jenkins and waits for a button to be pressed. Jenkins opens on this computer only.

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

## Change something

The buttons are in `jenkins/jobs.groovy`, and what they do is in `jenkins/deploy.groovy`. After a change, run
`docker compose up --build --detach` again.
