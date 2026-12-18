pipeline {
    agent any

    parameters {
        booleanParam name: 'BUILD_SERVICES', defaultValue: true,
            description: 'OpenSlides-Service-Images aus den Submodulen bauen und pushen'
    }

    environment {
        REGISTRY        = 'ghcr.io/lsgserver'      // eigene Registry eintragen
        IMAGE_NAME      = "${REGISTRY}/openslides-k8s-installer"
        IMAGE_TAG       = "1.0.${env.BUILD_NUMBER}"
        SERVICE_TAG     = "4.3.${env.BUILD_NUMBER}"
        SERVICES        = 'proxy client backend auth media vote icc search projector'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                // OpenSlides services live in git submodules
                sh 'git submodule update --init --recursive'
            }
        }

        stage('Build & Push Deploy Image') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'registry-credentials',
                    usernameVariable: 'REG_USER',
                    passwordVariable: 'REG_PASS'
                )]) {
                    sh '''
                    echo "$REG_PASS" | docker login "$REGISTRY" -u "$REG_USER" --password-stdin
                    docker build -t "$IMAGE_NAME:$IMAGE_TAG" -t "$IMAGE_NAME:latest" .
                    docker push "$IMAGE_NAME:$IMAGE_TAG"
                    docker push "$IMAGE_NAME:latest"
                    '''
                }
            }
        }

        stage('Build & Push Service Images') {
            when { expression { params.BUILD_SERVICES } }
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'registry-credentials',
                    usernameVariable: 'REG_USER',
                    passwordVariable: 'REG_PASS'
                )]) {
                    sh '''
                    echo "$REG_PASS" | docker login "$REGISTRY" -u "$REG_USER" --password-stdin
                    for service in $SERVICES; do
                        ./dev/docker/build.sh -D "$REGISTRY" -t "$SERVICE_TAG" "$service"
                        docker push "$REGISTRY/openslides-$service:$SERVICE_TAG"
                    done
                    '''
                }
            }
        }

        // Deployment is handled by ArgoCD, see argocd/application.yml.
        // To use the freshly built images, update the image tags in
        // dev/kubernetes/ (or let ArgoCD Image Updater do it) and push.
    }

    post {
        success {
            echo "Build erfolgreich: ${IMAGE_NAME}:${IMAGE_TAG} (Services: ${SERVICE_TAG})"
        }
        failure {
            echo 'Pipeline fehlgeschlagen'
        }
        always {
            sh 'docker logout "$REGISTRY" || true'
            cleanWs()
        }
    }
}
