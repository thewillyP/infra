def images = [
    'python-devenv': 'ghcr.io/thewillyp/python-devenv:3.13',
]

pipeline {
    agent { label params.WHERE }

    options { disableConcurrentBuilds() }

    environment { IMAGE = "${images[params.WHAT]}" }

    stages {
        stage('Start on the laptop') {
            when { expression { params.WHERE == 'laptop' && params.ACTION == 'start' } }
            steps {
                sh '''
                    keys=$(cat "$HOME"/.ssh/*.pub)
                    docker run --detach --rm --pull always --name "$WHAT" \
                        --publish 127.0.0.1:2001:2001 \
                        --publish 127.0.0.1:8888:8888 \
                        --volume "$WHAT-home:/root" \
                        --volume "$LAPTOP_HOME/dev:/root/dev" \
                        "$IMAGE" devserver
                    echo "$keys" | docker exec --interactive "$WHAT" \
                        bash -c 'install -d -m 700 /root/.ssh && cat > /root/.ssh/authorized_keys'
                '''
                echo 'Running. Log in with: ssh -p 2001 root@localhost'
            }
        }
        stage('Stop on the laptop') {
            when { expression { params.WHERE == 'laptop' && params.ACTION == 'stop' } }
            steps {
                sh 'docker stop "$WHAT"'
            }
        }
    }
}
