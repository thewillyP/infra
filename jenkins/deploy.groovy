def things = [
    'python-devenv': [
        places: ['laptop', 'torch'],
        image: 'ghcr.io/thewillyp/python-devenv:3.13',
        command: 'devserver',
        ports: '2001 8888',
        sshPort: '2001',
        keys: '',
    ],
    'haskell-devenv': [
        places: ['laptop', 'torch'],
        image: 'ghcr.io/thewillyp/haskell-devenv:9.12',
        command: 'devserver',
        ports: '2003',
        sshPort: '2003',
        keys: '',
    ],
    'clearml-server': [
        places: ['laptop', 'aws'],
        image: '',
        command: '',
        ports: '',
        sshPort: '',
        keys: '',
    ],
    'clearml-slurm-autoscaler': [
        places: ['torch'],
        image: '',
        command: '',
        ports: '',
        sshPort: '',
        keys: '/clearml/jobs',
    ],
]

if (!(params.WHERE in things[params.WHAT].places)) {
    error("${params.WHAT} runs on ${things[params.WHAT].places.join(' or ')}, not on ${params.WHERE}.")
}

pipeline {
    agent {
        label {
            label params.WHERE
            retries 2
        }
    }

    environment {
        IMAGE = "${things[params.WHAT].image}"
        COMMAND = "${things[params.WHAT].command}"
        PORTS = "${things[params.WHAT].ports}"
        SSH_PORT = "${things[params.WHAT].sshPort}"
        KEYS = "${things[params.WHAT].keys}"
    }

    stages {
        stage('Keys') {
            when {
                beforeAgent true
                expression { params.ACTION == 'start' && things[params.WHAT].keys }
            }
            agent {
                label 'laptop'
            }
            steps {
                sh 'send-keys'
            }
        }
        stage('Run') {
            steps {
                sh 'PATH="/usr/local/lib/$WHERE:$PATH"; "$ACTION"'
            }
        }
    }
}
