# infra

One page of buttons that starts and stops things in different places.

Jenkins runs in Docker on the laptop and only holds the buttons. Helpers do the work: a container next to Jenkins for
the laptop and for AWS, and a Slurm job for Torch. Jenkins opens on this computer only.

| what | where |
|---|---|
| `python-devenv` | `laptop`, `torch` |
| `haskell-devenv` | `laptop`, `torch` |
| `clearml-server` | `laptop`, `aws` |
| `clearml-slurm-autoscaler` | `torch` |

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

The laptop helper controls Docker on this computer. Jenkins and the laptop helper can read `~/.ssh`, and the laptop
helper can also read the AWS key in `~/.aws`.

## Press a button

Type `localhost:8245` into the browser and log in as `admin` with the password from `.env`. Choose `deploy`, then
`Build with Parameters`, then what, where and start or stop.

`python-devenv` on the laptop:

- Log in with `ssh -p 2001 root@localhost`. The button copies the public keys from `~/.ssh` into the container.
- `~/dev` appears as `/root/dev`. The home folder is kept in the Docker volume `python-devenv-home`.
- Anything outside these two folders is gone after stop.

`python-devenv` on Torch:

- The helper on Torch must be running, see below. The box gets 4 CPUs and 24 GB for 6 hours.
- `SLURM` takes any `sbatch` options, without quotes, for example `--time=12:00:00 --mem=64G`. They win over the
  defaults, which are at the top of `torch/on-torch/thing-job`.
- `GPU` asks for one GPU of any kind. For a certain kind, tick it and also type for example `--gres=gpu:l40s:1`.
- The first time, a Tailscale link appears. Open it and log in. If the output then says the node is locked out, run the
  `tailscale lock sign` command it shows on the laptop.
- Log in with `ssh -p 2001 root@python-devenv-remote`. It accepts the keys in `~/.ssh/authorized_keys` on Torch.
- `~/dev` on Torch appears as `/root/dev`. Everything else is kept in `/scratch/$USER/python-devenv.ext3`.
- While Slurm looks for a machine, the button waits. You can close the page.

`haskell-devenv` works the same way in both places, with port 2003 and its own home folder. It also has a desktop for
programs that open a window. Put this into `~/.ssh/config` once:

```
Host haskell-devenv
    HostName 127.0.0.1
    Port 2003
    User root
    LocalForward 5901 /tmp/desktop

Host haskell-devenv-remote
    Port 2003
    User root
    LocalForward 5902 /tmp/desktop
```

While `ssh haskell-devenv` is open, `open vnc://localhost:5901` shows the desktop in Screen Sharing. The password is
`haskell`, which is no secret because only SSH leads there. For the one on Torch it is `ssh haskell-devenv-remote` and
port 5902.

## ClearML

`clearml-server` runs ClearML on the laptop or on a machine of its own on AWS. Both use the same copy of its data in S3
and the same web addresses, so jobs, plots and logins are the same in both places. It can be on in only one place at a
time: start refuses if it is still on in the other one.

To move it, press stop in one place and start in the other.

Before the first start, create two parameters in the AWS Parameter Store, in the region `us-east-1`:

- `/infra/cloudflare-token`, a `SecureString`: a Cloudflare token for the domain with the permissions `Cloudflare
  Tunnel` edit, `Access: Apps and Policies` edit, `DNS` edit and `Zone` read.
- `/infra/email`, a `String`: the email of the Cloudflare account that may open the website. It also gets the emails
  about costs.

Then:

- The website is `https://clearml.thewillyp.com`. Cloudflare first asks for the login of the Cloudflare account, once a
  month. After that, log in to ClearML as `admin` with the password in `/clearml/web-password` in the Parameter Store.
  The first start creates it.
- Jobs connect to `https://clearml-api.thewillyp.com`. Everything a job needs is in the Parameter Store under
  `/clearml/jobs/`, each value named like its environment variable.
- ClearML's file server is `https://clearml-files.thewillyp.com`. It takes the same login as the website, or the key of
  a job. Deleting a job on the website deletes its files, there and in S3.
- Tasks in the queue `services`, such as sweeps, run next to the server. Stop ends them.
- Stop shuts ClearML down, saves its data to the S3 bucket `thewillyp-infra` and compares the copy with the original.
  Only then it deletes the data where it ran. If saving goes wrong, it deletes nothing and the output says so.
- Start loads this copy. A crash or a restart loses nothing. If the disk itself is lost, everything since the last stop
  is gone, except what jobs sent straight to S3.
- Sweeps may set environment variables for their containers, but cannot open folders of the computer they run on.

Nothing can connect to it from outside. It opens a tunnel to Cloudflare.

### On the laptop

- The laptop must be on, awake and online while jobs run, because they report to it.
- After a restart of the laptop or of Docker, it goes on by itself. `colima stop` is fine. `colima delete` is not: it
  deletes everything since the last stop.
- It needs about 2.5 GB of the memory of Colima, next to everything else in it. With 8 GB, that fits only while no dev
  box is in use. With both on, use for example `colima start --cpu 4 --memory 12`. `clearml-server/laptop.yaml` keeps
  it this small.
- Its data is in the Docker volume `infra_things`.

### On AWS

- While it is on, it costs about $0.22 an hour. While it is off, only what is in S3 costs money.
- Stop deletes the machine and its disk, and says so once AWS has neither any more. If saving goes wrong, the machine
  stays on and costs money.
- The disk is what AWS calls EBS, a part of EC2. It costs $0.08 per GB a month while it exists and is in the $0.22. To
  see that none is left, open `EC2`, `Volumes` on the AWS website.
- An email comes when a month costs more than $10, and again at $20. Nothing is turned off by it.

### Where files go

- A job uploads its checkpoints and images, also images of plots, to the address in `default_output_uri` in the
  `~/clearml.conf` of the computer that sent it. Here that is `s3://thewillyp-clearml`, so they go straight to the S3
  bucket and never touch the server.
- Without that line they go to the file server. That is part of the data of the server, so stop saves it to S3 with
  everything else and start loads it again.
- The code of a job must ask for this: `output_uri=True` in `Task.init`, and after it, for images,
  `task.get_logger().set_default_upload_destination(uri=task.output_uri)`.
- The website shows images from S3 only if the browser has the AWS key. Type it in once under `Settings`,
  `Configuration`, `Web App Cloud Access`: the bucket, `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` from
  `/clearml/jobs/`, and the region `us-east-1`. Graphs of numbers need no key, they are in the database of the server.
- Without an `s3://` address, one upload can be at most 100 MB, because it passes through Cloudflare.
- Whatever uploads to S3 needs the AWS key under `/clearml/jobs/` and the Python package `clearml[s3]`. Jobs get the key
  by themselves.

To send jobs from a computer, run `clearml-init` there and paste what the website shows under `Settings`, `Workspace`,
`Create new credentials`. Then fill in two places in `~/clearml.conf`:

- `key`, `secret` and `region` (`us-east-1`) under `aws`, `s3`. The first two are `AWS_ACCESS_KEY_ID` and
  `AWS_SECRET_ACCESS_KEY` under `/clearml/jobs/`.
- `default_output_uri` under `development`: `s3://thewillyp-clearml`.

## ClearML jobs on Torch

`clearml-slurm-autoscaler` on `torch` runs the tasks of the ClearML queue `torch` as Slurm jobs, one job per task. It is
[a program of its own](https://github.com/thewillyP/clearml-slurm-autoscaler), and this button gives it a place to run.

- `clearml-server` must have been started and be on, and the helper on Torch must be running, see below. Leave
  `clearml-server` on while jobs run, because they report to it.
- Start submits a small Slurm job that lasts up to a week. Then start it again. Stop ends it, and the jobs it has
  submitted go on. The next start picks them up.
- While `clearml-server` is off, it waits and tries again every 30 seconds.
- A task needs a container image with `clearml-agent` in it. It can bring any `sbatch` options, see the page of the
  program. The defaults are at the top of `clearml-slurm-autoscaler/queues/torch.sh`: 4 CPUs, 16 GB and 3 hours. The
  output of the Slurm jobs is in `/scratch/$USER/logs`.
- A job sees your folder `/scratch/$USER` under the same path as on Torch. Everything else it writes is gone when it
  ends.
- Another script in `queues` is another queue, named like the script.

Jobs need the keys under `/clearml/jobs/` in the AWS Parameter Store. At every start, the laptop helper reads them there
and saves them on Torch in `~/.torch-helper/clearml-slurm-autoscaler/keys`, a file only your account can open. Jobs read
that file when they begin, so delete it only when none are left. The AWS key in it reaches nothing but the files of
jobs. The key in `~/.aws` never leaves the laptop. Jenkins never sees either of them.

## Start the helper on Torch

Torch wants the VPN and a Microsoft login. The Slurm job joins Tailscale, so only starting it needs these two. It runs
for a week, then start it again.

1. Turn on the VPN and Tailscale. `ssh torch` must be set up in `~/.ssh/config`.
2. Choose `start-torch-helper`, then `Build Now`, and open the `Console Output` of the new build.
3. Open the Microsoft link it shows, type the PIN and log in. Then click `I logged in`.
4. The first time, a Tailscale link appears as well. Open it and log in.
5. Turn the VPN off when it says so. The build turns green once the helper on Torch has run its first order.

If the last step takes long, restart Tailscale: `tailscale down`, then `tailscale up`.

The Slurm job runs an SSH server in the `python-devenv` container, with `~/.ssh` from Torch. It accepts the keys in
`~/.ssh/authorized_keys` there, so a key of the `torch` entry in `~/.ssh/config` must be in that file. Through it,
Jenkins starts its helper on the Torch machine itself, where Slurm works. After a lost connection, Jenkins connects
again by itself. If the helper stays offline, open `Manage Jenkins`, `Nodes`, `torch`, `Log`.

On Torch, everything is in `~/.torch-helper`, and `~/.torch-helper/log` shows what the Slurm job is doing.

## Change something

- `jenkins/deploy.groovy` has the list of things: places, image, command, ports, and where their keys are in the AWS
  Parameter Store. Jenkins reads it from this folder at every press, so save it and press.
- `jenkins/jobs.groovy` has the buttons. A new thing needs its name there as well.
- `laptop`, `torch` and `aws` have one place each. `start` and `stop` in there do the work.
- `clearml-server` is ClearML itself and knows nothing about the machine it runs on. `containers` has its containers and
  how they start (`up`) and stop (`down`). `accounts` has what it needs besides: the web addresses, the passwords and
  the bucket for files, described for OpenTofu. The addresses and the name of the bucket are in `settings.tf`.
- `clearml-server/aws.tfvars` is the kind of machine and the disk it gets on AWS, and `clearml-server/laptop.yaml` is
  what is different on the laptop, such as less memory. A change counts from the next start after a stop.
- `aws` knows nothing about ClearML. `machine` describes a machine for any thing, `shared` what exists only once, such
  as the cost limit, and `on-machine` runs where the thing runs, on AWS or on the laptop: it loads the data, calls `up`
  or `down`, and saves the data.
- `torch/on-torch` and `clearml-slurm-autoscaler` are copied to Torch each time Jenkins connects to it, so a change
  there needs no VPN. A thing with a file `job` of its own runs that on Torch, any other `torch/on-torch/thing-job`.
- `jenkins/casc.yaml` has the list of helpers.

After a change to anything but `jenkins/deploy.groovy`, run `docker compose up --build --detach` again.
