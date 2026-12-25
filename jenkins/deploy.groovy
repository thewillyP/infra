def things = [
    'python-devenv': [
        places: ['laptop', 'torch'],
        image: 'ghcr.io/thewillyp/python-devenv:3.13',
        command: 'devserver',
        ports: '2001 8888',
        sshPort: '2001',
    ],
    'haskell-devenv': [
        places: ['laptop', 'torch'],
        image: 'ghcr.io/thewillyp/haskell-devenv:9.12',
        command: 'devserver',
        ports: '2003',
        sshPort: '2003',
    ],
    'clearml-server': [
        places: ['aws'],
        image: '',
        command: '',
        ports: '',
        sshPort: '',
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
    }

    stages {
        stage('Run') {
            steps {
                sh 'PATH="/usr/local/lib/$WHERE:$PATH"; "$ACTION"'
            }
        }
    }
}
