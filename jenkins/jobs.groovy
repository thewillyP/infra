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
