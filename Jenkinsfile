pipeline {
    agent any

    triggers {
        githubPush()
        pollSCM('* * * * *')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '15'))
        timeout(time: 15, unit: 'MINUTES')
    }

    environment {
        IMAGE_TAG      = "ci-${env.BUILD_NUMBER ?: 'local'}"
        BACKEND_PORT   = '13000'
        FRONTEND_PORT  = '18080'
        SMOKE_TIMEOUT  = '45'
        VERIFY_RESTART = '1'
    }

    stages {
        stage('Validar credenciales (Jenkins Credentials Store)') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'github-ccp-pat',
                    usernameVariable: 'GH_USER',
                    passwordVariable: 'GH_TOKEN'
                )]) {
                    sh '''
                        set -eu
                        echo "Validando credencial github-ccp-pat para usuario: ${GH_USER}"
                        response=$(curl -fsS \
                            -H "Accept: application/vnd.github+json" \
                            -H "Authorization: Bearer ${GH_TOKEN}" \
                            https://api.github.com/user)
                        printf '%s' "${response}" | grep -qi "\"login\":[[:space:]]*\"${GH_USER}\""
                        echo "Credencial verificada en GitHub API para ${GH_USER}."
                    '''
                }
            }
        }

        stage('Pruebas unitarias y reporte JUnit') {
            agent {
                docker {
                    image 'node:20.18.1-alpine3.20'
                    reuseNode true
                }
            }
            environment {
                NPM_CONFIG_CACHE = "${env.WORKSPACE}/.npm-cache"
            }
            steps {
                dir('backend') {
                    sh 'npm ci --no-audit --no-fund && npm run test:ci'
                }
            }
            post {
                always {
                    junit testResults: 'backend/reportes/junit.xml', allowEmptyResults: true
                }
            }
        }

        stage('Construir imágenes Docker (Backend y Frontend)') {
            steps {
                sh '''
                    set -eu
                    docker compose version
                    docker compose build
                '''
            }
        }

        stage('Desplegar y probar comunicación inter-contenedor') {
            steps {
                sh '''
                    set -eu
                    docker compose down -v --remove-orphans || true
                    docker compose up -d
                    docker compose ps
                    docker network inspect ci-network --format '{{range .Containers}}{{.Name}}={{.IPv4Address}} {{end}}'
                    sh scripts/smoke_test.sh
                '''
            }
        }
    }

    post {
        failure {
            sh 'docker compose logs --tail=100 || true'
        }
        always {
            sh 'docker compose down -v --remove-orphans || true'
            sh 'rm -rf .npm-cache || true'
        }
        success {
            echo "Build #${env.BUILD_NUMBER} EXITOSO: backend y frontend (${env.IMAGE_TAG}) validados en ci-network."
        }
    }
}
