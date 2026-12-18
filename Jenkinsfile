pipeline {
    agent any

    parameters {
        booleanParam name: 'BUILD_SERVICES', defaultValue: true,
            description: 'OpenSlides-Service-Images aus den Submodulen bauen und pushen'
        booleanParam name: 'DEPLOY', defaultValue: false,
            description: 'Kubernetes-Manifeste auf den Cluster ausrollen'
    }

    environment {
        REGISTRY        = 'ghcr.io/lsgserver'      // eigene Registry eintragen
        IMAGE_NAME      = "${REGISTRY}/openslides-k8s-installer"
        IMAGE_TAG       = "1.0.${env.BUILD_NUMBER}"
        SERVICE_TAG     = "4.3.${env.BUILD_NUMBER}"
        K8S_NAMESPACE   = 'openslides'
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

        stage('Deploy to Kubernetes') {
            when { expression { params.DEPLOY } }
            steps {
                withCredentials([file(credentialsId: 'kubeconfig', variable: 'KUBECONFIG')]) {
                    sh '''
                    cp -r dev/kubernetes deploy-manifests
                    # use the freshly built images
                    if [ "${BUILD_SERVICES}" = "true" ]; then
                        sed -i "s|ghcr.io/openslides/openslides/openslides-\\(.*\\):latest|$REGISTRY/openslides-\\1:$SERVICE_TAG|" deploy-manifests/*.yml
                    fi
                    kubectl apply -f deploy-manifests/00-namespace.yml
                    kubectl apply -f deploy-manifests/01-secrets.yml
                    kubectl apply -f deploy-manifests/02-config.yml
                    # backend tier (postgres, redis and all internal services)
                    kubectl apply -f deploy-manifests/10-postgres.yml
                    kubectl apply -f deploy-manifests/11-redis.yml
                    kubectl apply -f deploy-manifests/20-backend.yml
                    kubectl apply -f deploy-manifests/21-auth.yml
                    kubectl apply -f deploy-manifests/22-autoupdate.yml
                    kubectl apply -f deploy-manifests/23-media.yml
                    kubectl apply -f deploy-manifests/24-vote.yml
                    kubectl apply -f deploy-manifests/25-icc.yml
                    kubectl apply -f deploy-manifests/26-search.yml
                    kubectl apply -f deploy-manifests/27-projector.yml
                    # frontend tier (client and proxy, scaled by HPA)
                    kubectl apply -f deploy-manifests/40-frontend-client.yml
                    kubectl apply -f deploy-manifests/41-frontend-proxy.yml
                    kubectl -n "$K8S_NAMESPACE" rollout status statefulset/postgres
                    kubectl -n "$K8S_NAMESPACE" rollout status deployment/proxy
                    '''
                }
            }
        }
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
