# infra

One page of buttons that starts and stops things in different places.

Jenkins runs in Docker on the laptop and only holds the buttons. Helpers do the work: a container next to Jenkins for
the laptop and for AWS, and a Slurm job for Torch. Jenkins opens on this computer only.

| what | where |
|---|---|
| `python-devenv` | `laptop`, `torch`, `aws` |
| `haskell-devenv` | `laptop`, `torch`, `aws` |
| `clearml-server` | `laptop`, `aws` |
| `clearml-slurm-autoscaler` | `torch` |
| `clearml-aws-autoscaler` | `laptop`, `aws` |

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
  defaults, which are at the top of `places/torch/on-torch/thing-job`.
- `GPU` asks for one GPU of any kind. For a certain kind, tick it and also type for example `--gres=gpu:l40s:1`.
- The first time, a Tailscale link appears. Open it and log in. If the output then says the node is locked out, run the
  `tailscale lock sign` command it shows on the laptop.
- Log in with `ssh -p 2001 root@python-devenv-remote`. It accepts the keys in `~/.ssh/authorized_keys` on Torch.
- `~/dev` on Torch appears as `/root/dev`, and `/scratch/$USER` under the same path as on Torch. Everything else is kept
  in `/scratch/$USER/python-devenv.ext3`.
- While Slurm looks for a machine, the button waits. You can close the page.

`python-devenv` on AWS:

- It is a machine of its own with 4 CPUs, 16 GB and a disk of 50 GB. While it is on, it costs about $0.18 an hour. The
  size is in `things/python-devenv/aws.tfvars`.
- With `GPU` ticked, the machine also has one NVIDIA L4 with 24 GB, for about $0.82 an hour. It is the one in
  `aws-gpu.tfvars`. The end of the output shows the GPU.
- With and without the GPU, it is the same box with the same home folder. To switch, press stop, then start with the
  other tick. Stop needs no tick.
- The first time, a Tailscale link appears, as on Torch, and the same goes for the lock.
- Log in with `ssh -p 2001 root@python-devenv-aws`. The button copies the public keys from `~/.ssh` into it. Nothing can
  connect to it from the internet.
- It shares nothing with the one on the laptop. Its home folder starts empty and has a `~/dev` of its own.
- Stop saves the home folder to S3, compares the copy and deletes the machine. Start loads it again. Anything outside
  the home folder is gone after stop.

`haskell-devenv` works the same way in all three places, with port 2003 and its own home folder. On AWS it has no
machine with a GPU. It also has a desktop for programs that open a window. Put this into `~/.ssh/config` once:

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

Host haskell-devenv-aws
    Port 2003
    User root
    LocalForward 5903 /tmp/desktop
```

While `ssh haskell-devenv` is open, `open vnc://localhost:5901` shows the desktop in Screen Sharing. The password is
`haskell`, which is no secret because only SSH leads there. For the one on Torch it is `ssh haskell-devenv-remote` and
port 5902, for the one on AWS `ssh haskell-devenv-aws` and port 5903.

## ClearML

`clearml-server` runs ClearML on the laptop or on a machine of its own on AWS. Both use the same copy of its data in S3
and the same web addresses, so jobs, plots and logins are the same in both places. It can be on in only one place at a
time: start refuses if it is still on in the other one.

To move it, press stop in one place and start in the other.

Before the first start, create three parameters in the AWS Parameter Store, in the region `us-east-1`:

- `/infra/domain`, a `String`: a domain in the Cloudflare account, for example `example.com`.
- `/infra/cloudflare-token`, a `SecureString`: a Cloudflare token for the domain with the permissions `Cloudflare
  Tunnel` edit, `Access: Apps and Policies` edit, `DNS` edit and `Zone` read.
- `/infra/email`, a `String`: the email of the Cloudflare account that may open the website. It also gets the emails
  about costs.

Then:

- The website is at `clearml.` in front of the domain. Cloudflare first asks for the login of the Cloudflare account,
  once a month. After that, log in to ClearML as `admin` with the password in `/clearml/web-password` in the Parameter
  Store. The first start creates it.
- Jobs connect to `clearml-api.` in front of the domain. Everything a job needs is in the Parameter Store under
  `/clearml/jobs/`, each value named like its environment variable.
- ClearML's file server is at `clearml-files.` in front of the domain. It takes the same login as the website, or the
  key of a job. Deleting a job on the website deletes its files, there and in S3.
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
  box is in use. With both on, use for example `colima start --cpu 4 --memory 12`. The file
  `things/clearml-server/laptop.yaml` keeps it this small.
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

### Another domain

1. Add the new domain to the same Cloudflare account. The token needs `DNS` edit and `Zone` read for both domains.
2. When no jobs run, change `/infra/domain` and press start. This moves the addresses at Cloudflare and the ones under
   `/clearml/`.
3. Press start for the autoscalers, so that new jobs get the new addresses.
4. Change the addresses in `~/clearml.conf` on every computer that sends jobs.

Links to files on the file server keep the old address and stop working. Files in S3 are not affected.

## ClearML jobs on Torch

`clearml-slurm-autoscaler` on `torch` runs the tasks of the ClearML queue `torch` as Slurm jobs, one job per task. It is
[a program of its own](https://github.com/thewillyP/clearml-slurm-autoscaler), and this button gives it a place to run.

- `clearml-server` must have been started and be on, and the helper on Torch must be running, see below. Leave
  `clearml-server` on while jobs run, because they report to it.
- Start submits a small Slurm job that lasts up to a week. Then start it again. Stop ends it, and the jobs it has
  submitted go on. The next start picks them up.
- While `clearml-server` is off, it waits and tries again every 30 seconds.
- A task needs a container image with `clearml-agent` in it. It can bring any `sbatch` options, see the page of the
  program. The defaults are at the top of `things/clearml-slurm-autoscaler/queues/torch.sh`: 4 CPUs, 16 GB and 3 hours.
  The output of the Slurm jobs is in `/scratch/$USER/logs`.
- A job sees your folder `/scratch/$USER` under the same path as on Torch. Everything else it writes is gone when it
  ends.
- Another script in `queues` is another queue, named like the script.

Jobs need the keys under `/clearml/jobs/` in the AWS Parameter Store. At every start, the laptop helper reads them there
and saves them on Torch in `~/.torch-helper/clearml-slurm-autoscaler/keys`, a file only your account can open. Jobs read
that file when they begin, so delete it only when none are left. The AWS key in it reaches nothing but the files of
jobs. The key in `~/.aws` never leaves the laptop. Jenkins never sees either of them.

## ClearML jobs on AWS

`clearml-aws-autoscaler` runs the tasks of the ClearML queues in the table below. It starts a machine on AWS for each
waiting job, and deletes machines that have had no job for 5 minutes. It is ClearML's own autoscaler with a few lines
around it.

- `clearml-server` must be on. Start the autoscaler in the same place as `clearml-server`. It can be on in only one
  place at a time. On the laptop it uses the memory of one small program. On AWS it gets a small machine of its own for
  about $0.02 an hour.
- Send a job to one of the queues below. It takes some minutes to start, because the new machine first installs
  ClearML's agent and downloads the image of the job. While a machine has nothing to do, the next job starts at once.
- A job has no time limit. To give it one, send it with `aws.max_hours=3`, or set `max_hours` in the section `aws` of
  the task. After that many hours the job is ended. ClearML then shows it as failed, and its log says why.
- The queues are in `things/clearml-aws-autoscaler/queues.yaml`: the kind of machine, its disk, how many there may be at
  once, and the 5 minutes. After a change, run `docker compose up --build --detach` and press start again. This does not
  touch jobs that run.

| queue | machine | most at once | cost of each, an hour |
|---|---|---|---|
| `aws` | 4 real CPU cores, 16 GB, disk of 50 GB | 5 | $0.24 |
| `aws-spot` | the same machine as `aws`, but AWS can take it back | 5 | about $0.10 |
| `aws-2-cores` | 2 real CPU cores, 16 GB, disk of 50 GB | 5 | $0.18 |
| `aws-gpu` | 4 CPUs, 16 GB, one NVIDIA L4 with 24 GB, disk of 100 GB | 2 | $0.82 |

- **Stop deletes all these machines, also those with a job on them.** ClearML then shows these jobs as aborted. Jobs
  that still wait stay in the queue until the next start.
- Turn off this one first and `clearml-server` after it. `clearml-server` cannot be stopped while this one is on.
- If stop says that machines may still be on, press it again. On the AWS website they are under `EC2`, `Instances`, with
  the name `clearml-aws-job`.
- If the laptop is off or asleep, running jobs go on, but no machine is started or deleted. A machine then deletes
  itself after 20 minutes without a job. A job that never ends keeps its machine on, unless it has a time limit.
- If AWS takes a machine of `aws-spot` back, its job goes back into the queue and continues from its last checkpoint on
  the next machine. A job that saves no checkpoints starts again from the beginning.
- If AWS refuses a machine, for example because of a limit of the account, the job waits and the autoscaler tries again
  every 30 seconds. `docker logs clearml-aws-autoscaler` on the laptop shows what it does.
- A task needs a container image. The two settings at the end of the `Dockerfile` of `meta_learn` make the agent use the
  packages in the image as they are. Everything a job writes outside S3 is gone with the machine.

The machines are Ubuntu, because ClearML's start script is made for it. Nothing can connect to them from the internet,
and they have no rights on AWS. The jobs get the keys under `/clearml/jobs/`, as on Torch. The autoscaler has an AWS key
of its own, under `/clearml/aws-autoscaler/`, which can only start the machines in `queues.yaml` and delete them again.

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

## How it is built

There are two kinds of folders, and they do not know each other:

- `things` has a folder for each thing. It says what to run, never where.
- `places` has a folder for each place. It says how to get a computer there, never what for.

`shared` puts the two together. `start` gets a computer from the place, loads the data and runs the thing. `stop` does
the same backwards.

A thing has a file `settings`, which `deploy` reads at every press. Everything else is only there if the thing needs it:

| file | what for |
|---|---|
| `settings` | `PLACES` it may run in. `IMAGE`, `COMMAND`, `PORTS` and `SSH_PORT` if it is one container. |
| `containers` | for more than one container: how they start (`up`) and stop (`down`), with their data in `data` |
| `accounts` | what it needs besides a computer, such as web addresses, passwords and rights, for OpenTofu |
| `aws.tfvars` | the kind of machine and the disk it gets on AWS, and `aws-gpu.tfvars` the same with `GPU` ticked |
| `laptop.yaml` | what is different for `containers` in this place, such as less memory. Any place can have one. |
| `job` | a Slurm job of its own for Torch |

`ONE_COPY=yes` in `settings` means that all places share one copy of the data, so it can be on in only one of them at a
time. `NEEDS` is another thing that cannot be stopped while this one is on. `KEYS` is where its keys are in the AWS
Parameter Store. They are sent to Torch.

A place has a file `settings` with the helper that does the work, and a file `place` with three functions:

| function | what it does |
|---|---|
| `get_computer` | makes sure there is a computer |
| `run_there` | copies a folder to it and runs a script in there |
| `give_back` | gives the computer back once the data is safe |

`FORGETS=yes` in `settings` means that the computer is gone after stop, so the data of everything there goes to S3.

Torch is different, because Slurm gives out its computers and they have no Docker. It has a `start` and `stop` of its
own in `places/torch/on-torch`, which run on Torch.

## Change something

- **A new thing:** add its folder to `things`, and its name to the list in `jenkins/jobs.groovy`.
- **A new place:** add its folder to `places`, and its name to the same list. Then add it to `PLACES` of the things that
  may run there.
- **A setting:** change it in the file `settings` of the thing, save and press.
- `shared/account` is what exists only once on AWS, such as the cost limit and how long old copies stay.
- OpenTofu keeps notes about everything it made on AWS and Cloudflare, with passwords in them, under `tofu/` in the S3
  bucket `thewillyp-infra`. They are encrypted with the passphrase `/infra/tofu-passphrase` in the Parameter Store,
  which the first press makes. Keep a copy of it outside AWS: without it, nobody can read the notes, and the buttons for
  ClearML and AWS no longer work. If the output says `decryption failed`, it is not the right one.
- What goes to Torch is copied there each time Jenkins connects to it, so a change needs no VPN.
- `helper` is the container that does the work on the laptop. `jenkins/casc.yaml` has the list of helpers.

A change to `settings` or `jenkins/deploy.groovy` counts at the next press. After any other change, run
`docker compose up --build --detach` again.
