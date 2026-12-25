pipeline {
    agent { label 'laptop' }

    options {
        disableConcurrentBuilds()
        timeout(time: 30, unit: 'MINUTES')
    }

    stages {
        stage('Clean up') {
            steps {
                sh 'rm -f pin logged-in'
            }
        }
        stage('Start') {
            failFast true
            parallel {
                stage('Torch') {
                    steps {
                        sh 'start-torch-helper'
                    }
                }
                stage('PIN') {
                    steps {
                        sh 'until [ -e pin ]; do sleep 1; done'
                        input message: readFile('pin'), ok: 'I logged in'
                        sh 'touch logged-in'
                    }
                }
            }
        }
        stage('Check') {
            agent {
                label {
                    label 'torch'
                    retries 2
                }
            }
            steps {
                sh 'hostname && squeue --user "$USER"'
            }
        }
    }
}
