def settingsIn(String folder) {
    def settings = [:]
    for (line in new File("/infra/${folder}/settings").text.readLines()) {
        if (line && !line.startsWith('#')) {
            def (name, value) = line.split('=', 2)
            settings[name] = value
        }
    }
    return settings
}

def thing = settingsIn("things/${params.WHAT}")
def place = settingsIn("places/${params.WHERE}")
def places = thing.PLACES.split(' ')

if (!(params.WHERE in places)) {
    error("${params.WHAT} runs on ${places.join(' or ')}, not on ${params.WHERE}.")
}

pipeline {
    agent {
        label {
            label place.HELPER
            retries 2
        }
    }

    stages {
        stage('Keys') {
            when {
                beforeAgent true
                expression { params.ACTION == 'start' && thing.KEYS }
            }
            agent {
                label 'laptop'
            }
            steps {
                withEnv(["KEYS=${thing.KEYS}"]) {
                    sh 'send-keys'
                }
            }
        }
        stage('Run') {
            steps {
                withEnv((thing + place).collect { name, value -> "${name}=${value}".toString() }) {
                    sh '"$ACTION"'
                }
            }
        }
    }
}
