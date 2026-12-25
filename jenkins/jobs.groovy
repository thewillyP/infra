pipelineJob('deploy') {
    description('Start or stop one thing in one place')
    parameters {
        choiceParam('WHAT', ['python-devenv'], 'the thing')
        choiceParam('WHERE', ['laptop'], 'the place')
        choiceParam('ACTION', ['start', 'stop'], '')
    }
    definition {
        cps {
            script(new File('/usr/local/jenkins/deploy.groovy').text)
            sandbox(true)
        }
    }
}

pipelineJob('start-torch-helper') {
    description('Start the helper on Torch. Turn the VPN on first. It runs for a week.')
    definition {
        cps {
            script(new File('/usr/local/jenkins/torch-helper.groovy').text)
            sandbox(true)
        }
    }
}
