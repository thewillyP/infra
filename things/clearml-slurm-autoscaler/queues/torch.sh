#!/bin/bash
#SBATCH --account=torch_pr_466_general
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=03:00:00
#SBATCH --requeue
#SBATCH --output=/scratch/%u/logs/%x-%A_%a.out
# Runs one ClearML task in its container. The autoscaler sets TASK_ID, TASK_IMAGE, TASK_IMAGE_OPTIONS, TASK_SETUP and
# the variables named in PASSED. The keys come from a file, so that they are not in the job script.
set -euo pipefail

mkdir -p "$SLURM_TMPDIR/tmp" "$SLURM_TMPDIR/home"
if [ -d ~/.ssh ]; then cp -r ~/.ssh "$SLURM_TMPDIR/home/.ssh"; fi

image=${TASK_IMAGE:?"The task has no container image"}
case $image in *://* | /*) ;; *) image=docker://$image ;; esac
read -ra options <<< "$TASK_IMAGE_OPTIONS"
if [ -n "${SLURM_JOB_GPUS:-}" ]; then options+=(--nv); fi

for name in $PASSED; do export "SINGULARITYENV_$name=${!name}"; done
while IFS= read -r setting; do
    export "SINGULARITYENV_$setting"
done < ~/.torch-helper/clearml-slurm-autoscaler/keys

# Only one job at a time looks for the image. The first one downloads and saves it, the others then find it. Without this,
# jobs that start together each save their own copy over the one the others already run from, and those crash.
flock --close "/scratch/$USER/image.lock" singularity exec "$image" true

exec singularity exec --containall --cleanenv "${options[@]}" \
    --bind "$SLURM_TMPDIR/tmp":/tmp \
    --bind "$SLURM_TMPDIR/home":"$HOME" \
    --bind "/scratch/$USER" \
    "$image" bash -c "$TASK_SETUP
exec clearml-agent execute --full-monitoring --id $TASK_ID"
