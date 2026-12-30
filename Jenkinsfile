
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 30, unit: 'MINUTES')
    }

    triggers {
        githubPush()
    }

    parameters {
        booleanParam(
            name: 'RUN_SONAR',
            defaultValue: false,
            description: 'Activer SonarQube et Quality Gate'
        )
    }

    environment {
        TAG = "${BUILD_NUMBER}"
    }

    stages {

        stage('Tests PHPUnit') {
            steps {
                sh '''
                    echo "===== Construction de l'image de test ====="
                    docker build --target test -t besoins-test:$TAG .

                    echo "===== Préparation des rapports ====="
                    rm -rf reports
                    mkdir -p reports

                    TEST_CONTAINER="besoins-test-run-$BUILD_NUMBER"
                    docker rm -f "$TEST_CONTAINER" 2>/dev/null || true

                    echo "===== Exécution des tests ====="
                    docker create --name "$TEST_CONTAINER" besoins-test:$TAG
                    docker start "$TEST_CONTAINER"

                    TEST_STATUS=$(docker wait "$TEST_CONTAINER")

                    docker logs "$TEST_CONTAINER"

                    echo "===== Récupération des rapports ====="
                    docker cp "$TEST_CONTAINER:/app/reports/." reports/ || true

                    docker rm "$TEST_CONTAINER"

                    if [ "$TEST_STATUS" -ne 0 ]; then
                        echo "ERREUR : les tests PHPUnit ont échoué."
                        exit "$TEST_STATUS"
                    fi

                    if [ ! -f reports/junit.xml ]; then
                        echo "ERREUR : rapport PHPUnit introuvable."
                        exit 1
                    fi

                    sed -i 's#/app/#/usr/src/#g' reports/*.xml

                    echo "Tests terminés avec succès."
                '''
            }

            post {
                always {
                    junit allowEmptyResults: true,
                          testResults: 'reports/junit.xml'
                }
            }
        }

        
stage('SonarQube') {
    when {
        expression { params.RUN_SONAR }
    }

    steps {
        withSonarQubeEnv('sonarqube') {
            sh '''
                echo "===== Analyse SonarQube ====="

                docker run --rm \
                    --network sonarqube-net \
                    -v jenkins_home:/var/jenkins_home \
                    -w "$WORKSPACE" \
                    -e SONAR_HOST_URL="$SONAR_HOST_URL" \
                    -e SONAR_TOKEN="$SONAR_AUTH_TOKEN" \
                    sonarsource/sonar-scanner-cli:11 \
                    -Dsonar.projectKey=gestion-besoins \
                    -Dsonar.projectName="Gestion des Besoins" \
                    -Dsonar.sources=. \
                    -Dsonar.tests=tests \
                    -Dsonar.php.tests.reportPath=reports/junit.xml

                echo "===== Vérification du rapport ====="
                test -f .scannerwork/report-task.txt

                echo "===== Copie du rapport vers Jenkins ====="
                cp .scannerwork/report-task.txt \
                   "$WORKSPACE/sonar-report-task.txt"

                cat "$WORKSPACE/sonar-report-task.txt"
            '''

            script {
                def taskFile = readFile('sonar-report-task.txt')
                def taskId = taskFile.readLines()
                    .find { it.startsWith('ceTaskId=') }
                    ?.substring('ceTaskId='.length())

                if (!taskId) {
                    error('SonarQube task ID introuvable')
                }

                env.SONAR_CE_TASK_ID = taskId
            }
        }
    }
}

stage('Quality Gate') {
    when {
        expression { params.RUN_SONAR }
    }

    steps {
        timeout(time: 10, unit: 'MINUTES') {
            waitForQualityGate abortPipeline: true
        }
    }
}


        stage('Quality Gate') {
            when {
                expression { params.RUN_SONAR }
            }

            steps {
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Construction image Docker') {
            steps {
                sh '''
                    echo "===== Construction de l'image de production ====="
                    docker build -t besoins:$TAG .
                    docker tag besoins:$TAG besoins:latest
                '''
            }
        }

        stage('Scan de sécurité Trivy') {
            steps {
                sh '''
                    echo "===== Analyse des vulnérabilités ====="

                    docker run --rm \
                        -v /var/run/docker.sock:/var/run/docker.sock \
                        aquasec/trivy:0.69.3 \
                        image \
                        --exit-code 1 \
                        --severity CRITICAL \
                        --ignore-unfixed \
                        besoins:$TAG
                '''
            }
        }

        stage('Publication locale') {
            steps {
                sh '''
                    echo "===== Image prête pour le déploiement local ====="
                    docker images besoins:$TAG
                    echo "Image disponible : besoins:$TAG"
                '''
            }
        }
    }

    post {
        success {
            echo 'Pipeline CI/CD terminé avec succès !'
        }

        failure {
            echo 'Le pipeline a échoué. Consultez la console Jenkins.'
        }

        always {
            sh '''
                docker rmi besoins-test:$TAG 2>/dev/null || true
                docker image prune -f
            '''
        }
    }
}
