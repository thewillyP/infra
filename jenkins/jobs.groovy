pipelineJob('deploy') {
    description('Start or stop one thing in one place')
    parameters {
        choiceParam('WHAT', [
            'python-devenv', 'haskell-devenv', 'clearml-server', 'clearml-slurm-autoscaler', 'clearml-aws-autoscaler',
        ], 'the thing')
        choiceParam('WHERE', ['laptop', 'torch', 'aws'], 'the place')
        choiceParam('ACTION', ['start', 'stop'], '')
        booleanParam('GPU', false, 'Torch and AWS only: ask for a GPU')
        stringParam('SLURM', '', 'Torch only: any sbatch options, for example --time=12:00:00 --mem=64G')
    }
    definition {
        cps {
            script("evaluate(new File('/infra/jenkins/deploy.groovy').text)")
            sandbox(false)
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
