pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        skipStagesAfterUnstable()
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
                            def image = sh(
                                script: '''awk '/^FROM/{for(i=2;i<=NF;i++) if($i !~ /^--/){print $i; exit}}' vote/Dockerfile''',
                                returnStdout: true
                            ).trim()

                            docker.image(image).inside {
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
                            def image = sh(
                                script: '''awk '/^FROM/{for(i=2;i<=NF;i++) if($i !~ /^--/){print $i; exit}}' result/Dockerfile''',
                                returnStdout: true
                            ).trim()

                            docker.image(image).inside {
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
                            def image = sh(
                                script: '''awk '/^FROM/{for(i=2;i<=NF;i++) if($i !~ /^--/){print $i; exit}}' worker/Dockerfile''',
                                returnStdout: true
                            ).trim()

                            docker.image(image).inside {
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

            // Vote service tests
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

                        .venv/bin/pip install \
                            -r requirements.txt pytest==8.3.5

                        .venv/bin/python -m pytest -v \
                            --junitxml="$WORKSPACE/test-reports/vote.xml"
                    '''
                )
            }

            // Result service tests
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

            // Worker service tests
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
                }
            }
        }
    }

    post {
        success {
            echo 'All microservices built successfully'
        }

        failure {
            echo 'Pipeline failed. Subsequent stages stopped.'
        }
    }
}
