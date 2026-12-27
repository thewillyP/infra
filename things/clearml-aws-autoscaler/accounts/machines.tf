locals {
  settings = yamldecode(file("${path.module}/../queues.yaml"))
  queues   = local.settings.queues

  # Every machine for a job and its disk have this name. The rights of the autoscaler and stop go by it.
  name = "clearml-aws-job"

  # Ubuntu 22.04, because the start script of ClearML is made for it. The one for GPUs also has the NVIDIA driver.
  gpu = { for queue, type in data.aws_ec2_instance_type.machine : queue => length(type.gpus) > 0 }
  images = {
    for queue, gpu in local.gpu : queue => gpu ? (
      "deeplearning/ami/x86_64/base-oss-nvidia-driver-gpu-ubuntu-22.04/latest/ami-id"
    ) : "canonical/ubuntu/server/22.04/stable/current/amd64/hvm/ebs-gp2/ami-id"
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_region" "here" {}

data "aws_ec2_instance_type" "machine" {
  for_each      = local.queues
  instance_type = each.value.machine_type
}

data "aws_ssm_parameter" "ubuntu" {
  for_each = local.images
  name     = "/aws/service/${each.value}"
}

data "aws_ec2_instance_type_offerings" "zones" {
  for_each      = local.queues
  location_type = "availability-zone"

  filter {
    name   = "instance-type"
    values = [each.value.machine_type]
  }
}

data "aws_vpc" "net" {
  default = true
}

data "aws_subnets" "net" {
  for_each = local.queues

  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.net.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
  filter {
    name   = "availability-zone"
    values = data.aws_ec2_instance_type_offerings.zones[each.key].locations
  }
}

resource "aws_security_group" "only_out" {
  name        = local.name
  description = "Nothing can connect to the machine"
  vpc_id      = data.aws_vpc.net.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

locals {
  spot    = { InstanceMarketOptions = { MarketType = "spot" } }
  subnets = { for queue, found in data.aws_subnets.net : queue => sort(found.ids)[0] }

  # In the words of ClearML's autoscaler. It passes extra_configurations on to AWS as they are. Its own is_spot asks AWS
  # in an old way that knows no names for machines, so a spot machine is asked for in there.
  machines = {
    for queue, wanted in local.queues : queue => {
      ami_id             = data.aws_ssm_parameter.ubuntu[queue].insecure_value
      instance_type      = wanted.machine_type
      subnet_id          = local.subnets[queue]
      security_group_ids = [aws_security_group.only_out.id]
      cpu_only           = !local.gpu[queue]
      is_spot            = false

      extra_configurations = merge({ for name, kind in local.spot : name => kind if wanted.spot }, {
        BlockDeviceMappings = [{
          DeviceName = "/dev/sda1"
          Ebs = {
            VolumeType          = "gp3"
            VolumeSize          = wanted.disk_gb
            Encrypted           = true
            DeleteOnTermination = true
          }
        }]
        MetadataOptions = {
          HttpTokens              = "required"
          HttpPutResponseHopLimit = 1
        }
        TagSpecifications = [
          for part in ["instance", "volume"] : {
            ResourceType = part
            Tags         = [{ Key = "Name", Value = local.name }, { Key = "queue", Value = queue }]
          }
        ]
      })
    }
  }
}
