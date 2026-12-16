
pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        timestamps()
    }

    stages {

        stage('Checkout') {
            steps {
                echo 'Checking out source code from GitHub'
                checkout scm
            }
        }

        stage('Install Dependencies') {
            steps {
                bat 'python -m venv .venv'
                bat '".venv\\Scripts\\python.exe" -m pip install --upgrade pip'
                bat '".venv\\Scripts\\python.exe" -m pip install -r services\\catalogue\\requirements.txt -r services\\metadata\\requirements.txt pytest'
            }
        }

        stage('Run Automated Tests') {
            steps {
                bat '".venv\\Scripts\\python.exe" -m pytest tests\\ -v --junitxml=pytest-results.xml'
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'pytest-results.xml'
                }
            }
        }

        stage('Build Catalogue Docker Image') {
            steps {
                bat 'docker build -t media-catalogue:%BUILD_NUMBER% services\\catalogue'
            }
        }

        stage('Build Metadata Docker Image') {
            steps {
                bat 'docker build -t media-metadata:%BUILD_NUMBER% services\\metadata'
            }
        }

        stage('Push Images to Amazon ECR') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'aws-ecr-credentials',
                        usernameVariable: 'AWS_ACCESS_KEY_ID',
                        passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                    )
                ]) {
                    bat '''
                    aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin 008469330837.dkr.ecr.ap-south-1.amazonaws.com

                    docker tag media-catalogue:%BUILD_NUMBER% 008469330837.dkr.ecr.ap-south-1.amazonaws.com/media-catalogue:build-%BUILD_NUMBER%

                    docker tag media-metadata:%BUILD_NUMBER% 008469330837.dkr.ecr.ap-south-1.amazonaws.com/media-metadata:build-%BUILD_NUMBER%

                    docker push 008469330837.dkr.ecr.ap-south-1.amazonaws.com/media-catalogue:build-%BUILD_NUMBER%

                    docker push 008469330837.dkr.ecr.ap-south-1.amazonaws.com/media-metadata:build-%BUILD_NUMBER%
                    '''
                }
            }
        }
    }

    post {
        success {
            echo 'CI/CD Pipeline completed successfully! Both images pushed to Amazon ECR.'
        }

        failure {
            echo 'Pipeline failed. Check the stage logs for details.'
        }
    }
}
