pipeline {
    agent { label 'jenkins-agent-node-label' }

    triggers {
        githubPush()
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
    }

    stages {
        stage('SCM checkout') {
            steps {
                git branch: 'main', url: 'https://github.com/d-invisible/java-springboot-gradle-app'
                script {
                    env.IMAGE_TAG = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
                    currentBuild.description = "Image: ${env.IMAGE_TAG.take(12)}"
                }
            }
        }

        stage('Build') {
            steps {
                sh 'chmod +x gradlew'
                sh './gradlew clean build --max-workers=1 --stacktrace'
                archiveArtifacts artifacts: 'build/libs/project-1.jar', fingerprint: true
            }
            post {
                always {
                    junit testResults: 'build/test-results/test/*.xml', allowEmptyResults: true
                }
            }
        }

        stage('Docker image') {
            steps {
                sh 'docker build -t "project-gradle-docker-1:$IMAGE_TAG" .'
            }
        }

        stage('Docker push to DockerHub') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_TOKEN'
                )]) {
                    script {
                        env.DOCKER_IMAGE = "${env.DOCKER_USER}/my-app"
                        env.DEPLOY_IMAGE = "${env.DOCKER_IMAGE}:${env.IMAGE_TAG}"
                    }
                    sh '''
                        set -eu
                        trap 'docker logout >/dev/null 2>&1 || true' EXIT
                        echo "$DOCKER_TOKEN" | docker login -u "$DOCKER_USER" --password-stdin
                        docker tag "project-gradle-docker-1:$IMAGE_TAG" "$DEPLOY_IMAGE"
                        docker tag "project-gradle-docker-1:$IMAGE_TAG" "$DOCKER_IMAGE:latest"
                        docker push "$DEPLOY_IMAGE"
                        docker push "$DOCKER_IMAGE:latest"
                    '''
                }
            }
        }

        stage('Prepare deployment') {
            steps {
                script {
                    def manifest = readFile('kubedeploy.yml')
                    if (!manifest.contains('image: IMAGE_REFERENCE')) {
                        error 'kubedeploy.yml must contain the image: IMAGE_REFERENCE placeholder.'
                    }
                    writeFile(
                        file: 'kubedeploy.rendered.yml',
                        text: manifest.replace('image: IMAGE_REFERENCE', "image: ${env.DEPLOY_IMAGE}")
                    )
                    echo "Deploying ${env.DEPLOY_IMAGE}"
                }
                archiveArtifacts artifacts: 'kubedeploy.rendered.yml', fingerprint: true
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                sshPublisher(
                    failOnError: true,
                    continueOnError: false,
                    publishers: [sshPublisherDesc(
                        configName: 'kmaster-node-server',
                        transfers: [sshTransfer(
                            cleanRemote: false,
                            excludes: '',
                            execCommand: '''
                                set -eu
                                kubectl apply -f kubedeploy.rendered.yml
                                kubectl rollout status deployment/dini-64-deploy --timeout=180s
                            ''',
                            execTimeout: 240000,
                            flatten: false,
                            makeEmptyDirs: false,
                            noDefaultExcludes: false,
                            patternSeparator: '[, ]+',
                            remoteDirectory: '.',
                            remoteDirectorySDF: false,
                            removePrefix: '',
                            sourceFiles: 'kubedeploy.rendered.yml'
                        )],
                        usePromotionTimestamp: false,
                        useWorkspaceInPromotion: false,
                        verbose: false
                    )]
                )
            }
        }
    }
}
