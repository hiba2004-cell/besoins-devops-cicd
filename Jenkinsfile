pipeline {
  agent any
  options { timestamps(); disableConcurrentBuilds(); timeout(time: 30, unit: 'MINUTES') }
  triggers { githubPush() }
  environment {
    AWS_REGION = 'eu-west-3'
    TAG = "${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(7)}"
  }
  stages {
    stage('Tests') {
      steps {
        sh '''
          docker build --target test -t besoins-test:$TAG .
          rm -rf reports; mkdir reports
          docker run --rm -v "$PWD/reports:/app/reports" besoins-test:$TAG
          sed -i 's#/app/#/usr/src/#g' reports/*.xml
        '''
      }
      post { always { junit allowEmptyResults: true, testResults: 'reports/junit.xml' } }
    }
    stage('SonarQube') {
      steps {
        withSonarQubeEnv('sonarqube') {
          sh 'docker run --rm -u $(id -u):$(id -g) -e SONAR_HOST_URL -e SONAR_TOKEN="$SONAR_AUTH_TOKEN" -v "$PWD:/usr/src" sonarsource/sonar-scanner-cli:11'
        }
      }
    }
    stage('Quality Gate') {
      steps { timeout(time: 10, unit: 'MINUTES') { waitForQualityGate abortPipeline: true } }
    }
    stage('Image et scan') {
      steps {
        sh '''
          docker build -t besoins:$TAG .
          docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:0.69.3 \
            image --exit-code 1 --severity CRITICAL --ignore-unfixed besoins:$TAG
        '''
      }
    }
    stage('Push ECR') {
      steps {
        sh '''
          ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
          REGISTRY=$ACCOUNT.dkr.ecr.$AWS_REGION.amazonaws.com
          aws ecr get-login-password --region $AWS_REGION | docker login -u AWS --password-stdin $REGISTRY
          docker tag besoins:$TAG $REGISTRY/besoins:$TAG
          docker push $REGISTRY/besoins:$TAG
          echo $REGISTRY/besoins:$TAG > image.txt
        '''
      }
    }
    stage('Deploiement Kubernetes') {
      steps {
        withCredentials([file(credentialsId: 'kubeconfig', variable: 'KUBECONFIG'),
                         string(credentialsId: 'db-pass', variable: 'DB_PASS'),
                         string(credentialsId: 'db-root-pass', variable: 'DB_ROOT_PASS'),
                         string(credentialsId: 'webhook-secret', variable: 'WEBHOOK_SECRET')]) {
          sh './scripts/deploy.sh "$(cat image.txt)"'
        }
      }
    }
  }
  post { always { sh 'docker rmi besoins-test:$TAG || true; docker image prune -f' } }
}
