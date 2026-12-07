// Application CI/CD: test -> build images -> push to ECR -> helm deploy to EKS.
// Jenkins authenticates to AWS through the EC2 instance profile, so no AWS keys are stored in Jenkins.
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
        timeout(time: 30, unit: 'MINUTES')
    }

    environment {
        AWS_REGION   = 'ap-southeast-2'
        CLUSTER_NAME = 'demo-eks'
        PROJECT      = 'demo-app'          // matches ECR repo prefix: demo-app-backend / demo-app-frontend
        NAMESPACE    = 'demo-app'
        RELEASE      = 'demo-app'
    }

    stages {

        stage('Init') {
            steps {
                script {
                    def account = sh(script: 'aws sts get-caller-identity --query Account --output text', returnStdout: true).trim()
                    def shortSha = sh(script: 'git rev-parse --short=7 HEAD', returnStdout: true).trim()
                    env.ECR_REGISTRY = "${account}.dkr.ecr.${AWS_REGION}.amazonaws.com"
                    env.IMAGE_TAG    = "${BUILD_NUMBER}-${shortSha}"
                    env.BACKEND_IMAGE  = "${env.ECR_REGISTRY}/${PROJECT}-backend"
                    env.FRONTEND_IMAGE = "${env.ECR_REGISTRY}/${PROJECT}-frontend"
                }
                echo "Registry: ${env.ECR_REGISTRY} | Tag: ${env.IMAGE_TAG}"
            }
        }

        stage('Test backend') {
            steps {
                // Runs inside a throwaway Node container so the Jenkins host needs no Node install
                sh 'docker run --rm -v "$PWD/app/backend":/app -w /app node:20-alpine node --test'
            }
        }

        stage('Lint Helm chart') {
            steps {
                sh '''
                    helm lint helm/demo-app \
                      --set backend.image.repository=x --set frontend.image.repository=x
                '''
            }
        }

        stage('Build images') {
            parallel {
                stage('Backend') {
                    steps {
                        sh 'docker build -t $BACKEND_IMAGE:$IMAGE_TAG app/backend'
                    }
                }
                stage('Frontend') {
                    steps {
                        sh 'docker build -t $FRONTEND_IMAGE:$IMAGE_TAG app/frontend'
                    }
                }
            }
        }

        stage('Push to ECR') {
            when { expression { return !env.BRANCH_NAME || env.BRANCH_NAME == 'main' } }
            steps {
                sh '''
                    aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $ECR_REGISTRY
                    docker push $BACKEND_IMAGE:$IMAGE_TAG
                    docker push $FRONTEND_IMAGE:$IMAGE_TAG
                '''
            }
        }

        stage('Deploy to EKS') {
            when { expression { return !env.BRANCH_NAME || env.BRANCH_NAME == 'main' } }
            steps {
                sh '''
                    aws eks update-kubeconfig --name $CLUSTER_NAME --region $AWS_REGION

                    # --atomic rolls back automatically if the new pods never become Ready
                    helm upgrade --install $RELEASE helm/demo-app \
                      --namespace $NAMESPACE --create-namespace \
                      --set backend.image.repository=$BACKEND_IMAGE   --set backend.image.tag=$IMAGE_TAG \
                      --set frontend.image.repository=$FRONTEND_IMAGE --set frontend.image.tag=$IMAGE_TAG \
                      --atomic --wait --timeout 5m
                '''
            }
        }

        stage('Verify') {
            when { expression { return !env.BRANCH_NAME || env.BRANCH_NAME == 'main' } }
            steps {
                sh '''
                    kubectl -n $NAMESPACE rollout status deployment/$RELEASE-backend --timeout=120s
                    kubectl -n $NAMESPACE rollout status deployment/$RELEASE-frontend --timeout=120s
                    kubectl -n $NAMESPACE get pods,svc,ingress
                '''
            }
        }
    }

    post {
        success { echo "Deployed ${env.IMAGE_TAG} to ${env.CLUSTER_NAME}" }
        failure { echo 'Pipeline failed - check the failing stage above. helm --atomic has already rolled back any failed release.' }
        always  { sh 'docker image prune -f || true' }
    }
}
