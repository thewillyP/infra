# /// script
# requires-python = "==3.13.*"
# dependencies = ["boto3==1.45.8", "clearml==2.4.2"]
# ///
# ClearML's own autoscaler for AWS with the settings from the environment. The two classes add what it lacks: they look
# at AWS for which machines are on. Also, ClearML 2.4.2 calls spin_up_worker with resource, which its own one does not
# take.
import json
import logging
import os
import sys
from pathlib import Path
from typing import Any

import boto3
from clearml.automation.auto_scaler import AutoScaler, ScalerConfig, WorkerId
from clearml.automation.aws_driver import AWSDriver
from clearml.backend_api.session.client import APIClient

WORKERS = "clearml-aws-autoscaler"
AT_MOST = json.loads(os.environ["AT_MOST"])


def machines_on() -> dict[str, str]:
    pages = (
        boto3.client("ec2")
        .get_paginator("describe_instances")
        .paginate(
            Filters=[
                {"Name": "tag:Name", "Values": [os.environ["MACHINE_NAME"]]},
                {"Name": "instance-state-name", "Values": ["pending", "running"]},
            ]
        )
    )
    return {
        machine["InstanceId"]: tag["Value"]
        for page in pages
        for reservation in page["Reservations"]
        for machine in reservation["Instances"]
        for tag in machine["Tags"]
        if tag["Key"] == "queue"
    }


class Machines(AWSDriver):
    def instance_id_command(self) -> str:
        return "cat /var/lib/cloud/data/instance-id"

    def spin_up_worker(self, resource: dict, worker_prefix: str, queue_name: str, task_id: str | None) -> str:
        on = list(machines_on().values()).count(queue_name)
        if on >= AT_MOST[queue_name]:
            raise RuntimeError(f"{queue_name} already has {on} machines, which is the most at once")
        return super().spin_up_worker(resource, worker_prefix, queue_name, task_id)


class Autoscaler(AutoScaler):
    def get_workers(self) -> list[Any]:
        on = machines_on()
        return [worker for worker in super().get_workers() if WorkerId(worker.id).cloud_id in on]


def run() -> None:
    logging.basicConfig(format="%(asctime)s %(message)s", level=logging.WARNING)
    logger = logging.getLogger("autoscaler")
    logger.setLevel(logging.INFO)

    keys = Path("jobs.env").read_text()
    machines = Machines(
        git_user="",
        git_pass="",
        extra_clearml_conf=Path("agent.conf").read_text(),
        api_server=os.environ["CLEARML_API_HOST"],
        web_server=os.environ["CLEARML_WEB_HOST"],
        files_server=os.environ["CLEARML_FILES_HOST"],
        # The start script would write these into its log, so job-machine takes them from the file with the keys.
        access_key="",
        secret_key="",
        auth_token="",
        extra_vm_bash_script=f"cat > /root/jobs.env << 'KEYS'\n{keys}KEYS\n{Path('job-machine').read_text()}",
        docker_image="python:3.13",
        aws_region=os.environ["AWS_DEFAULT_REGION"],
        use_credentials_chain=True,
    )
    config = ScalerConfig(
        max_idle_time_min=int(os.environ["IDLE_MINUTES"]),
        polling_interval_time_min=0.5,
        max_spin_up_time_min=15,
        workers_prefix=WORKERS,
        resource_configurations=json.loads(os.environ["MACHINES"]),
        queues={queue: [(queue, at_most)] for queue, at_most in AT_MOST.items()},
    )
    Autoscaler(config=config, driver=machines, logger=logger).start()


def end_jobs() -> None:
    tasks = APIClient().tasks
    for task in tasks.get_all(status=["in_progress"], only_fields=["id", "name", "last_worker"]):
        if (task.last_worker or "").startswith(f"{WORKERS}:"):
            why = "clearml-aws-autoscaler was stopped, which deletes the machines of its jobs"
            tasks.stopped(task=task.id, status_reason=why, status_message=why, force=True)
            print(f"The job {task.name} was still running and is stopped now.")


match sys.argv[1]:
    case "run":
        run()
    case "end-jobs":
        end_jobs()
