pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        skipStagesAfterUnstable()
    }

    parameters {
    booleanParam(
        name: 'RUN_CLEANUP',
        defaultValue: false,
        description: 'Remove application and monitoring resources after verification'
        )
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

        stage('Code Build') {
            stages {

                stage('Build Vote Service') {
                    steps {
                        script {
                            docker.image('python:3.11-slim').inside {
                                sh '''
                                    set -e
                                    BUILD_DIR=$(mktemp -d)
                                    cp -a vote/. "$BUILD_DIR/"
                                    cd "$BUILD_DIR"

                                    python -m venv .venv
                                    .venv/bin/pip install -r requirements.txt
                                    .venv/bin/pip check
                                    .venv/bin/python -m py_compile app.py
                                '''
                            }
                        }
                        echo 'Vote service build successful'
                    }
                }

                stage('Build Result Service') {
                    steps {
                        script {
                            docker.image('node:18-slim').inside {
                                sh '''
                                    set -e
                                    BUILD_DIR=$(mktemp -d)
                                    cp -a result/. "$BUILD_DIR/"
                                    cd "$BUILD_DIR"

                                    export HOME="$BUILD_DIR"

                                    if [ -f package-lock.json ]; then
                                        npm ci
                                    else
                                        npm install
                                    fi

                                    node --check server.js
                                '''
                            }
                        }
                        echo 'Result service build successful'
                    }
                }

                stage('Build Worker Service') {
                    steps {
                        script {
                            docker.image('mcr.microsoft.com/dotnet/sdk:7.0').inside {
                                sh '''
                                    set -e
                                    BUILD_DIR=$(mktemp -d)
                                    cp -a worker/. "$BUILD_DIR/"
                                    cd "$BUILD_DIR"

                                    export HOME="$BUILD_DIR"
                                    export DOTNET_CLI_HOME="$BUILD_DIR"
                                    export XDG_DATA_HOME="$BUILD_DIR/.local/share"
                                    export NUGET_PACKAGES="$BUILD_DIR/.nuget"

                                    mkdir -p "$XDG_DATA_HOME" "$NUGET_PACKAGES"

                                    dotnet restore
                                    dotnet build -c Release --no-restore
                                '''
                            }
                        }
                        echo 'Worker service build successful'
                    }
                }
            }
        }

        stage('Code Unit Testing') {
            steps {
                script {
                    dir('test-reports') {
                        deleteDir()
                    }

                    sh 'mkdir -p test-reports'

                    def voteStatus = 1
                    def resultStatus = 1
                    def workerStatus = 1

                    docker.image('python:3.11-slim').inside {
                        voteStatus = sh(
                            returnStatus: true,
                            script: '''
                                set -e
                                BUILD_DIR=$(mktemp -d)

                                cp -a vote/. "$BUILD_DIR/"
                                cp tests/vote/test_vote.py "$BUILD_DIR/"

                                cd "$BUILD_DIR"

                                python -m venv .venv
                                .venv/bin/pip install -r requirements.txt pytest==8.3.5

                                .venv/bin/python -m pytest -v \
                                    --junitxml="$WORKSPACE/test-reports/vote.xml"
                            '''
                        )
                    }

                    docker.image('node:18-slim').inside {
                        resultStatus = sh(
                            returnStatus: true,
                            script: '''
                                set -e
                                BUILD_DIR=$(mktemp -d)

                                cp result/voteCounts.js "$BUILD_DIR/"
                                cp tests/result/voteCounts.test.js "$BUILD_DIR/"

                                cd "$BUILD_DIR"

                                node --test --test-reporter=junit \
                                    voteCounts.test.js \
                                    > "$WORKSPACE/test-reports/result.xml"
                            '''
                        )
                    }

                    docker.image('mcr.microsoft.com/dotnet/sdk:7.0').inside {
                        workerStatus = sh(
                            returnStatus: true,
                            script: '''
                                set -e
                                BUILD_DIR=$(mktemp -d)

                                cp -a worker "$BUILD_DIR/"
                                mkdir -p "$BUILD_DIR/tests"
                                cp -a tests/worker "$BUILD_DIR/tests/"

                                export HOME="$BUILD_DIR"
                                export DOTNET_CLI_HOME="$BUILD_DIR"
                                export XDG_DATA_HOME="$BUILD_DIR/.local/share"
                                export NUGET_PACKAGES="$BUILD_DIR/.nuget"

                                mkdir -p "$XDG_DATA_HOME" "$NUGET_PACKAGES"

                                cd "$BUILD_DIR"

                                dotnet test tests/worker/Worker.Tests.csproj \
                                    --logger "junit;LogFilePath=$WORKSPACE/test-reports/worker.xml"
                            '''
                        )
                    }

                    if (voteStatus != 0 ||
                        resultStatus != 0 ||
                        workerStatus != 0) {
                        error('Unit tests failed. Pipeline stopped.')
                    }

                    sh '''
                        test -s test-reports/vote.xml
                        test -s test-reports/result.xml
                        test -s test-reports/worker.xml
                    '''

                    echo 'All microservice unit tests passed'
                }
            }

            post {
                always {
                    junit testResults: 'test-reports/*.xml',
                          allowEmptyResults: true
                }
            }
        }

        stage('Docker Image Creation') {
            steps {
                script {
                    env.IMAGE_NAMESPACE = 'balach9305'

                    def commitId = sh(
                        script: 'git rev-parse --short HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = "build-${env.BUILD_NUMBER}-${commitId}"

                    withCredentials([
                        usernamePassword(
                            credentialsId: 'dockerhub-credentials',
                            usernameVariable: 'HUB_USER',
                            passwordVariable: 'HUB_TOKEN'
                        )
                    ]) {
                        sh '''
                            set -eu
                            set +x

                            export DOCKER_CONFIG=$(mktemp -d)
                            trap 'rm -rf "$DOCKER_CONFIG"' EXIT

                            echo "$HUB_TOKEN" | docker login \
                                --username "$HUB_USER" \
                                --password-stdin

                            echo "Building Vote image"

                            docker build \
                                -f vote/Dockerfile.ci \
                                -t "$IMAGE_NAMESPACE/voting-vote:$IMAGE_TAG" \
                                vote/

                            echo "Building Result image"

                            docker build \
                                -f result/Dockerfile.ci \
                                -t "$IMAGE_NAMESPACE/voting-result:$IMAGE_TAG" \
                                result/

                            echo "Building Worker image"

                            docker build \
                                -f worker/Dockerfile.ci \
                                -t "$IMAGE_NAMESPACE/voting-worker:$IMAGE_TAG" \
                                worker/

                            echo "Pushing application images"

                            docker push "$IMAGE_NAMESPACE/voting-vote:$IMAGE_TAG"
                            docker push "$IMAGE_NAMESPACE/voting-result:$IMAGE_TAG"
                            docker push "$IMAGE_NAMESPACE/voting-worker:$IMAGE_TAG"

                            printf '%s\\n' \
                                "$IMAGE_NAMESPACE/voting-vote:$IMAGE_TAG" \
                                "$IMAGE_NAMESPACE/voting-result:$IMAGE_TAG" \
                                "$IMAGE_NAMESPACE/voting-worker:$IMAGE_TAG" \
                                > image-references.txt

                            cat image-references.txt

                            docker logout
                        '''
                    }

                    archiveArtifacts artifacts: 'image-references.txt'

                                        echo 'All Docker images successfully built and pushed'
                }
            }
        }

        stage('Functional Testing') {
            steps {
                dir('functional-reports') {
                    deleteDir()
                }

                sh 'bash ci/functional.sh'
            }

            post {
                always {
                    junit testResults: 'functional-reports/functional.xml',
                          allowEmptyResults: true

                                        archiveArtifacts artifacts: 'functional-reports/**/*',
                                     allowEmptyArchive: true
                }
            }
        }

        stage('Kubernetes Deployment') {
            steps {
                sh 'bash ci/deploy-k8s.sh'

                                archiveArtifacts artifacts: 'kubernetes-deployed.yaml'
            }
        }

        stage('Prometheus and Grafana') {
            steps {
                sh 'bash ci/deploy-monitoring.sh'
            }
        }
        stage('Cleanup') {
            when {
                expression {
                return params.RUN_CLEANUP
                }
            }

            steps {
                echo 'Waiting 10 minutes for application verification'

                sleep time: 10, unit: 'MINUTES'

                sh 'bash ci/cleanup.sh'
            }
        }
    }

    post {
        success {
            echo 'All pipeline stages completed successfully'
        }

        failure {
            echo 'Pipeline failed. Subsequent stages stopped.'
        }
    }
}
