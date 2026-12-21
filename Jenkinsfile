
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
    }
    triggers {
    githubPush()
    }

    environment {
        DOCKERHUB_REPO = 'saranyaviswanathan/firstdocker'
        CONTAINER_NAME = 'Demo-Container'
        APP_PORT = '8081'
    }

    stages {

        // STAGE 1: CHECKOUT SOURCE
        stage('Checkout Source') {
            steps {
                echo 'Checking out source from GitHub...'

                checkout scm

                script {
                    env.GIT_SHA = sh(
                        script: 'git rev-parse --short HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = "${BUILD_NUMBER}-${GIT_SHA}"
                    env.BACKUP_NAME =
                        "${CONTAINER_NAME}-backup-${BUILD_NUMBER}"

                    echo "Git commit: ${GIT_SHA}"
                    echo "Image tag: ${IMAGE_TAG}"
                }
            }
        }

        // STAGE 2: DOCKER BUILD AND TAG
        stage('Docker Build + Tag') {
            steps {
                echo 'Building Docker image...'

                sh '''
                    set -e

                    docker build \
                      -t ${DOCKERHUB_REPO}:${IMAGE_TAG} \
                      .
                '''

                echo 'Docker image built successfully.'
            }
        }

        // STAGE 3: REGISTRY LOGIN AND PUSH
        stage('Registry Login + Push') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'dockerhub-credentials',
                        usernameVariable: 'DOCKER_USER',
                        passwordVariable: 'DOCKER_PASS'
                    )
                ]) {
                    sh '''
                        set +x
                        set -e

                        echo "$DOCKER_PASS" | docker login \
                          --username "$DOCKER_USER" \
                          --password-stdin

                        docker push ${DOCKERHUB_REPO}:${IMAGE_TAG}

                        docker logout
                    '''
                }
            }
        }

        // STAGE 4: DEPLOY TO EC2
        stage('Deploy to EC2') {
            steps {
                script {
                    env.DEPLOY_ATTEMPTED = 'true'
                }

                sh '''
                    set -e

                    # Preserve previous container
                    if docker inspect ${CONTAINER_NAME} \
                       >/dev/null 2>&1; then

                        docker stop ${CONTAINER_NAME}
                        docker rename ${CONTAINER_NAME} ${BACKUP_NAME}
                    fi

                    # Start new application
                    docker run -d \
                      --name ${CONTAINER_NAME} \
                      --restart unless-stopped \
                      -p ${APP_PORT}:8080 \
                      ${DOCKERHUB_REPO}:${IMAGE_TAG}
                '''

                script {
                    env.NEW_CONTAINER_STARTED = 'true'
                }

                echo 'Application deployed to EC2.'
            }
        }

        // STAGE 5: HEALTH CHECK
        stage('Health Check') {
            steps {
                sh '''
                    set -e

                    echo "Checking application health..."

                    for i in $(seq 1 12); do

                        if curl -fsS \
                           http://127.0.0.1:${APP_PORT}/ \
                           >/dev/null; then

                            echo "Health check successful!"
                            exit 0
                        fi

                        echo "Waiting for application..."
                        sleep 5
                    done

                    echo "Health check failed!"
                    exit 1
                '''
            }
        }

        // STAGE 6: SUCCESS OR ROLLBACK
        stage('Rollback / Final Status') {
            steps {
                script {
                    if (currentBuild.currentResult == 'FAILURE') {

                        echo 'Deployment failed. Rolling back...'

                        sh '''
                            if docker inspect ${BACKUP_NAME} \
                               >/dev/null 2>&1; then

                                docker rm -f ${CONTAINER_NAME} \
                                  2>/dev/null || true

                                docker rename ${BACKUP_NAME} ${CONTAINER_NAME}

                                docker start ${CONTAINER_NAME}

                                echo "Previous container restored."

                            else
                                echo "No previous container available."
                            fi
                        '''

                        error('Deployment failed; rollback attempted.')

                    } else {

                        echo 'Deployment and health check successful!'

                        sh '''
                            docker rm -f ${BACKUP_NAME} \
                              2>/dev/null || true
                        '''
                    }
                }
            }
        }
    }

    post {
        success {
            echo 'CI/CD PIPELINE COMPLETED SUCCESSFULLY!'
        }

        failure {
            echo 'CI/CD PIPELINE FAILED!'
        }

        always {
            echo "Final build result: ${currentBuild.currentResult}"
        }
    }
}
