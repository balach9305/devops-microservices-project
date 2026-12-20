pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
    }

    triggers {
        githubPush()
    }

    stages {
        stage('Code Fetch') {
            steps {
                script {
                    def info = checkout scm

                    echo "Repository: ${info.GIT_URL}"
                    echo "Branch: ${info.GIT_BRANCH}"
                    echo "Commit: ${info.GIT_COMMIT}"
                }

                sh 'git status'

                echo 'Source code checkout successful'
            }
        }
    }
}
