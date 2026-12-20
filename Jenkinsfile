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
