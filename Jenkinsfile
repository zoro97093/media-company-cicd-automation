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
    }

    post {
        success {
            echo 'CI Pipeline completed successfully!'
        }
        failure {
            echo 'CI Pipeline failed. Check the stage logs.'
        }
    }
}
