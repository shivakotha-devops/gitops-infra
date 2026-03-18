// GitOps Terraform Pipeline
// On PR branches  → init, validate, fmt-check, plan (read-only)
// On merge to main → plan + manual approval gate + apply

pipeline {
  agent { label 'terraform' }   // Jenkins agent with terraform >= 1.7 + aws cli

  environment {
    TF_DIR             = "environments/dev"
    TF_VAR_FILE        = "terraform.tfvars"
    AWS_REGION         = "eu-west-1"
    AWS_CREDENTIALS_ID = "aws-dev-credentials"   // Jenkins Credential ID
    TF_IN_AUTOMATION   = "true"
    TF_CLI_ARGS        = "-no-color"
  }

  options {
    timeout(time: 30, unit: 'MINUTES')
    ansiColor('xterm')
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }

  stages {

    // ── 1. Checkout ────────────────────────────────────────────
    stage('Checkout') {
      steps {
        checkout scm
        script {
          env.GIT_COMMIT_SHORT = sh(returnStdout: true, script: 'git rev-parse --short HEAD').trim()
          env.GIT_AUTHOR       = sh(returnStdout: true, script: 'git log -1 --pretty=%an').trim()
          env.GIT_COMMIT_MSG   = sh(returnStdout: true, script: 'git log -1 --pretty=%B').trim()
        }
        echo "Building commit ${env.GIT_COMMIT_SHORT} by ${env.GIT_AUTHOR}"
      }
    }

    // ── 2. Terraform Init ──────────────────────────────────────
    stage('Terraform Init') {
      steps {
        withCredentials([[
          $class           : 'AmazonWebServicesCredentialsBinding',
          credentialsId    : env.AWS_CREDENTIALS_ID,
          accessKeyVariable: 'AWS_ACCESS_KEY_ID',
          secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
        ]]) {
          dir(env.TF_DIR) {
            sh 'terraform init -input=false -reconfigure'
          }
        }
      }
    }

    // ── 3. Validate ────────────────────────────────────────────
    stage('Terraform Validate') {
      steps {
        dir(env.TF_DIR) {
          sh 'terraform validate'
        }
      }
    }

    // ── 4. Format check ────────────────────────────────────────
    stage('Format Check') {
      steps {
        sh 'terraform fmt -check -recursive'
      }
    }

    // ── 5. Plan ────────────────────────────────────────────────
    stage('Terraform Plan') {
      steps {
        withCredentials([[
          $class           : 'AmazonWebServicesCredentialsBinding',
          credentialsId    : env.AWS_CREDENTIALS_ID,
          accessKeyVariable: 'AWS_ACCESS_KEY_ID',
          secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
        ]]) {
          dir(env.TF_DIR) {
            // -detailed-exitcode: 0=no changes, 1=error, 2=changes present
            sh '''
              terraform plan \
                -input=false \
                -var-file="${TF_VAR_FILE}" \
                -out=tfplan \
                -detailed-exitcode || [ $? -eq 2 ]
            '''
            sh 'terraform show -no-color tfplan > plan-output.txt'
            script {
              def plan = readFile('plan-output.txt')
              echo "──── PLAN OUTPUT ────\n${plan}\n──── END PLAN ────"
              currentBuild.description = "Commit: ${env.GIT_COMMIT_SHORT}\n" + plan.take(300)
            }
          }
        }
      }
      post {
        always {
          archiveArtifacts artifacts: "${env.TF_DIR}/plan-output.txt", allowEmptyArchive: true
        }
      }
    }

    // ── 6. Approval gate (main branch only) ───────────────────
    stage('Approval Gate') {
      when { branch 'main' }
      steps {
        timeout(time: 15, unit: 'MINUTES') {
          input(
            message : "Apply Terraform changes to DEV?\n" +
                      "Commit: ${env.GIT_COMMIT_SHORT} — ${env.GIT_COMMIT_MSG}\n" +
                      "Review plan-output.txt in Build Artifacts before approving.",
            ok      : "Apply to DEV"
          )
        }
      }
    }

    // ── 7. Apply (main branch only) ───────────────────────────
    stage('Terraform Apply') {
      when { branch 'main' }
      steps {
        withCredentials([[
          $class           : 'AmazonWebServicesCredentialsBinding',
          credentialsId    : env.AWS_CREDENTIALS_ID,
          accessKeyVariable: 'AWS_ACCESS_KEY_ID',
          secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
        ]]) {
          dir(env.TF_DIR) {
            sh 'terraform apply -input=false -auto-approve tfplan'
          }
        }
      }
    }

    // ── 8. Show outputs ────────────────────────────────────────
    stage('Outputs') {
      when { branch 'main' }
      steps {
        withCredentials([[
          $class           : 'AmazonWebServicesCredentialsBinding',
          credentialsId    : env.AWS_CREDENTIALS_ID,
          accessKeyVariable: 'AWS_ACCESS_KEY_ID',
          secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
        ]]) {
          dir(env.TF_DIR) {
            sh 'terraform output -no-color'
          }
        }
      }
    }

  } // end stages

  post {
    success {
      echo "Pipeline succeeded — ${env.GIT_COMMIT_SHORT} by ${env.GIT_AUTHOR}"
    }
    failure {
      echo "Pipeline FAILED for ${env.GIT_COMMIT_SHORT}. Review logs above."
      // Uncomment to add Slack notification:
      // slackSend channel: '#infra-alerts', color: 'danger',
      //   message: "Terraform pipeline FAILED: ${env.JOB_NAME} #${env.BUILD_NUMBER}"
    }
    always {
      cleanWs()
    }
  }
}
