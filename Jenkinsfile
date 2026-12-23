pipeline {
    agent any

    environment {
        DOCKERHUB_REPO = 'srinutechguru/p02-flask-app'
        IMAGE_TAG      = "v1.0.${BUILD_NUMBER}"
        APP_PORT       = '5005'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'ls -la'
            }
        }

        stage('Pre-Flight Checks') {
            steps {
                sh '''
                    grep -qi "^cryptography" requirements.txt || {
                        echo "ERROR: cryptography missing in requirements.txt (required for MySQL 8.0 auth)"
                        exit 1
                    }
                    echo "Pre-flight checks passed."
                '''
            }
        }

        stage('Build Docker Image') {
            steps {
                sh '''
                    docker build -t "${DOCKERHUB_REPO}:${IMAGE_TAG}" -t "${DOCKERHUB_REPO}:latest" .
                '''
            }
        }

        stage('Generate Runtime .env from Jenkins Credentials') {
            steps {
                withCredentials([
                    string(credentialsId: 'p02-mysql-root-pass', variable: 'MYSQL_ROOT_PASSWORD'),
                    string(credentialsId: 'p02-mysql-db',        variable: 'MYSQL_DATABASE'),
                    string(credentialsId: 'p02-mysql-user',      variable: 'MYSQL_USER'),
                    string(credentialsId: 'p02-mysql-pass',      variable: 'MYSQL_PASSWORD')
                ]) {
                    sh '''
                        set +x
                        cat <<EOF > .env
APP_PORT=${APP_PORT}
FLASK_ENV=production
MYSQL_HOST=p02-mysql
MYSQL_PORT=3306
MYSQL_DATABASE=${MYSQL_DATABASE}
MYSQL_USER=${MYSQL_USER}
MYSQL_PASSWORD=${MYSQL_PASSWORD}
MYSQL_ROOT_PASSWORD=${MYSQL_ROOT_PASSWORD}
EOF
                        set -x
                        echo "Temporary .env generated from Jenkins Credentials."
                    '''
                }
            }
        }

        stage('Deploy & Validate') {
            steps {
                sh '''
                    docker compose up -d --build
                    sleep 15
                    curl -sf "http://localhost:${APP_PORT}/health" | grep -q "UP"
                    echo "Health check passed!"
                '''
            }
        }

        stage('Push Image to Docker Hub') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_PASS'
                )]) {
                    sh '''
                        echo "${DOCKER_PASS}" | docker login -u "${DOCKER_USER}" --password-stdin
                        docker push "${DOCKERHUB_REPO}:${IMAGE_TAG}"
                        docker push "${DOCKERHUB_REPO}:latest"
                        docker logout
                    '''
                }
            }
        }
    }

    post {
        always {
            // Remove temporary .env from Jenkins workspace immediately after build
            sh 'rm -f .env'
        }
        success {
            echo "SUCCESS: ${DOCKERHUB_REPO}:${IMAGE_TAG} deployed and validated."
        }
        failure {
            echo "FAILED: Check stage logs above for build, credential, or health check errors."
        }
    }
}

