
pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        timestamps()
    }

    environment {
        AWS_REGION = 'ap-south-1'
        AWS_ACCOUNT_ID = '008469330837'
        ECR_REGISTRY = '008469330837.dkr.ecr.ap-south-1.amazonaws.com'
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

        stage('Resolve Immutable Image Digests') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'aws-ecr-credentials',
                        usernameVariable: 'AWS_ACCESS_KEY_ID',
                        passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                    )
                ]) {
                    script {
                        def catalogueDigest = bat(
                            returnStdout: true,
                            script: '''
                            @echo off
                            aws ecr batch-get-image --repository-name media-catalogue --image-ids imageTag=build-%BUILD_NUMBER% --region ap-south-1 --query "images[0].imageId.imageDigest" --output text
                            '''
                        ).trim()

                        def metadataDigest = bat(
                            returnStdout: true,
                            script: '''
                            @echo off
                            aws ecr batch-get-image --repository-name media-metadata --image-ids imageTag=build-%BUILD_NUMBER% --region ap-south-1 --query "images[0].imageId.imageDigest" --output text
                            '''
                        ).trim()

                        if (!catalogueDigest.startsWith('sha256:') ||
                            !metadataDigest.startsWith('sha256:')) {
                            error('Unable to resolve valid ECR image digests.')
                        }

                        env.CATALOGUE_IMAGE =
                            "${env.ECR_REGISTRY}/media-catalogue@${catalogueDigest}"

                        env.METADATA_IMAGE =
                            "${env.ECR_REGISTRY}/media-metadata@${metadataDigest}"

                        echo "Catalogue image digest resolved."
                        echo "Metadata image digest resolved."
                    }
                }
            }
        }

        stage('Prepare ECS Deployment Helper') {
            steps {
                writeFile file: 'deploy_ecs.py', text: '''import sys
import json
import time
import subprocess
import urllib.request

REGION = "ap-south-1"
ACCOUNT = "008469330837"

def aws_json(args):
    command = ["aws"] + args + [
        "--region", REGION,
        "--output", "json",
        "--no-cli-pager"
    ]

    result = subprocess.run(
        command,
        capture_output=True,
        text=True
    )

    if result.returncode != 0:
        raise RuntimeError(result.stderr)

    return json.loads(result.stdout)

def aws_run(args):
    command = ["aws"] + args + [
        "--region", REGION,
        "--no-cli-pager"
    ]

    result = subprocess.run(
        command,
        capture_output=True,
        text=True
    )

    if result.returncode != 0:
        raise RuntimeError(result.stderr)

    return result.stdout

def get_public_ip(cluster, service):
    for attempt in range(30):
        tasks = aws_json([
            "ecs", "list-tasks",
            "--cluster", cluster,
            "--service-name", service,
            "--desired-status", "RUNNING"
        ])

        if tasks.get("taskArns"):
            details = aws_json([
                "ecs", "describe-tasks",
                "--cluster", cluster,
                "--tasks", tasks["taskArns"][0]
            ])

            attachments = details["tasks"][0].get("attachments", [])

            for attachment in attachments:
                for detail in attachment.get("details", []):
                    if detail.get("name") == "networkInterfaceId":
                        eni = detail["value"]

                        network = aws_json([
                            "ec2", "describe-network-interfaces",
                            "--network-interface-ids", eni
                        ])

                        address = network["NetworkInterfaces"][0].get(
                            "Association", {}
                        ).get("PublicIp")

                        if address:
                            return address

        time.sleep(10)

    raise RuntimeError("Unable to obtain the ECS task public IP.")

def verify_health(cluster, service, port, expected_service):
    ip = get_public_ip(cluster, service)
    url = f"http://{ip}:{port}/health"

    print(f"Checking health endpoint: {url}")

    for attempt in range(30):
        try:
            with urllib.request.urlopen(url, timeout=5) as response:
                data = json.loads(response.read().decode())

                if (
                    response.status == 200
                    and data.get("status") == "healthy"
                    and data.get("service") == expected_service
                ):
                    print(f"Health check PASSED: {service}")
                    return

        except Exception as exc:
            print(f"Health check attempt {attempt + 1}: {exc}")

        time.sleep(10)

    raise RuntimeError(f"Health check failed for {service}")

def deploy(environment, service_type, image):
    cluster = f"media-cicd-{environment}"
    service = f"media-cicd-{environment}-{service_type}"
    family = service
    container_name = service_type

    port = 5000 if service_type == "catalogue" else 5001

    previous = aws_json([
        "ecs", "describe-services",
        "--cluster", cluster,
        "--services", service
    ])["services"][0]["taskDefinition"]

    print(f"Previous task definition: {previous}")

    current = aws_json([
        "ecs", "describe-task-definition",
        "--task-definition", family
    ])["taskDefinition"]

    allowed_fields = [
        "family",
        "taskRoleArn",
        "executionRoleArn",
        "networkMode",
        "containerDefinitions",
        "volumes",
        "placementConstraints",
        "requiresCompatibilities",
        "cpu",
        "memory",
        "tags",
        "pidMode",
        "ipcMode",
        "proxyConfiguration",
        "inferenceAccelerators",
        "ephemeralStorage",
        "runtimePlatform"
    ]

    definition = {
        key: current[key]
        for key in allowed_fields
        if key in current
    }

    found = False

    for container in definition["containerDefinitions"]:
        if container["name"] == container_name:
            container["image"] = image
            found = True

    if not found:
        raise RuntimeError(
            f"Container {container_name} not found in task definition."
        )

    registered = aws_json([
        "ecs", "register-task-definition",
        "--cli-input-json", json.dumps(definition)
    ])

    new_revision = registered["taskDefinition"]["taskDefinitionArn"]

    print(f"New task definition: {new_revision}")

    try:
        aws_run([
            "ecs", "update-service",
            "--cluster", cluster,
            "--service", service,
            "--task-definition", new_revision
        ])

        print(f"Deployment started: {service}")

        aws_run([
            "ecs", "wait", "services-stable",
            "--cluster", cluster,
            "--services", service
        ])

        status = aws_json([
            "ecs", "describe-services",
            "--cluster", cluster,
            "--services", service
        ])["services"][0]

        if status["taskDefinition"] != new_revision:
            raise RuntimeError(
                "ECS did not retain the requested task definition."
            )

        verify_health(cluster, service, port, service_type)

        print(f"Deployment successful: {service}")

    except Exception as deployment_error:
        print(f"Deployment failed: {deployment_error}")
        print(f"Rolling back to: {previous}")

        try:
            aws_run([
                "ecs", "update-service",
                "--cluster", cluster,
                "--service", service,
                "--task-definition", previous
            ])

            aws_run([
                "ecs", "wait", "services-stable",
                "--cluster", cluster,
                "--services", service
            ])

            print(f"Rollback completed: {service}")

        except Exception as rollback_error:
            print(f"CRITICAL: Rollback also failed: {rollback_error}")

        raise RuntimeError(
            f"Deployment failed for {service}; rollback attempted."
        )

if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] != "deploy":
        print("Usage: python deploy_ecs.py deploy ENV SERVICE IMAGE")
        sys.exit(1)

    deploy(sys.argv[2], sys.argv[3], sys.argv[4])
'''
                echo 'ECS deployment helper prepared.'
            }
        }

        stage('Deploy to Development') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'aws-ecr-credentials',
                        usernameVariable: 'AWS_ACCESS_KEY_ID',
                        passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                    )
                ]) {
                    bat "python deploy_ecs.py deploy dev catalogue ${env.CATALOGUE_IMAGE}"
                    bat "python deploy_ecs.py deploy dev metadata ${env.METADATA_IMAGE}"
                }
            }
        }

        stage('Approve Staging Deployment') {
            steps {
                input message: 'Development deployment verified. Promote the same images to Staging?',
                      ok: 'Deploy to Staging'
            }
        }

        stage('Deploy to Staging') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'aws-ecr-credentials',
                        usernameVariable: 'AWS_ACCESS_KEY_ID',
                        passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                    )
                ]) {
                    bat "python deploy_ecs.py deploy stage catalogue ${env.CATALOGUE_IMAGE}"
                    bat "python deploy_ecs.py deploy stage metadata ${env.METADATA_IMAGE}"
                }
            }
        }

        stage('Approve Production Deployment') {
            steps {
                input message: 'Staging deployment verified. Promote the same images to Production?',
                      ok: 'Deploy to Production'
            }
        }

        stage('Deploy to Production') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'aws-ecr-credentials',
                        usernameVariable: 'AWS_ACCESS_KEY_ID',
                        passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                    )
                ]) {
                    bat "python deploy_ecs.py deploy prod catalogue ${env.CATALOGUE_IMAGE}"
                    bat "python deploy_ecs.py deploy prod metadata ${env.METADATA_IMAGE}"
                }
            }
        }
    }

    post {
        success {
            echo 'CI/CD pipeline completed successfully. All six ECS services deployed and verified.'
        }

        failure {
            echo 'Pipeline failed. Check deployment logs and ECS service status. Jenkins attempted rollback for any failed service deployment.'
        }
    }
}
