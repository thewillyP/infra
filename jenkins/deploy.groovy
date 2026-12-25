def things = [
    'python-devenv': [
        image: 'ghcr.io/thewillyp/python-devenv:3.13',
        command: 'devserver',
        ports: '2001 8888',
        sshPort: '2001',
    ],
    'haskell-devenv': [
        image: 'ghcr.io/thewillyp/haskell-devenv:9.12',
        command: 'devserver',
        ports: '2003',
        sshPort: '2003',
    ],
]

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
                sh '"$ACTION"'
            }
        }
    }
}
