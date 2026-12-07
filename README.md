# Demo App on Amazon EKS — Terraform + Jenkins + Helm

A frontend + backend app serving **static/dummy data** (no database), packaged to practise the
full DevOps path: **Git → Jenkins → Docker → ECR → Helm → EKS**, with all infrastructure in Terraform.

```
.
├── app/
│   ├── backend/            Node.js API (zero dependencies, dummy data in src/data.js, tests included)
│   └── frontend/           Static HTML/JS served by nginx; proxies /api -> backend
├── helm/demo-app/          Helm chart (2 Deployments, 2 Services, ALB Ingress)
├── terraform/
│   ├── 00-state-backend/   S3 bucket for Terraform state            (run once, from laptop)
│   ├── 01-jenkins/         Jenkins controller EC2 + IAM + ECR repos  (run from laptop)
│   └── 02-eks/             VPC + EKS + node group + LB controller    (laptop OR Jenkins)
├── Jenkinsfile             App pipeline: test -> build -> push ECR -> helm deploy
├── jenkins/Jenkinsfile.infra   Optional pipeline that runs Terraform for the EKS stack
├── docker-compose.yml      Local smoke test
└── .gitignore
```

## Traffic and delivery flow

```
Browser ──> ALB (created by Ingress) ──> frontend pods (nginx) ──/api──> backend Service ──> backend pods

Developer ──git push──> GitHub ──webhook──> Jenkins (EC2)
   Jenkins: test -> docker build -> push ECR -> aws eks update-kubeconfig -> helm upgrade --install --atomic
```

## What to do first with Terraform (and why)

**Do not "create an EC2, then use it to create more EC2s".** That adds a hop with no benefit.
The real chicken-and-egg problem is: *Jenkins can't create itself.* So split Terraform into stacks
with separate state files and apply them in this order:

| Order | Stack | Run from | Purpose |
|------:|-------|----------|---------|
| 0 | `00-state-backend` | your laptop | S3 bucket for remote state. Its own state stays local. |
| 1 | `01-jenkins` | your laptop | **Jenkins controller EC2** + instance profile + ECR repos. This is the bootstrap. |
| 2 | `02-eks` | laptop first time, then Jenkins if you want | VPC, EKS cluster, node group, AWS Load Balancer Controller. |

Why this order:
- Jenkins must exist before any pipeline can run, so it has to be created by *you* (laptop/admin credentials).
- Keeping Jenkins in its own stack means destroying/rebuilding EKS never touches your CI server.
- Separate state per stack = smaller blast radius, faster plans.
- The Jenkins EC2 uses an **instance profile** (IAM role), so pipelines never need stored AWS keys.
- Stack 02 grants that Jenkins role cluster access through an **EKS access entry** (`jenkins_role_arn`).

For this learning project, run stacks 0, 1 and 2 from your laptop. Once Jenkins is up you can optionally
move stack 02 into the `Jenkinsfile.infra` pipeline (needs `attach_admin_policy = true`, or a custom scoped policy).
Later, if you need dynamic build capacity, add Jenkins agents (EC2 or Kubernetes pods) — that's the "more EC2" use case,
and it's a separate concern from bootstrapping.

## Prerequisites (on your laptop)

- AWS account + admin-capable credentials (`aws configure`), region `ap-southeast-2` (change everywhere if you prefer another)
- Terraform >= 1.10, AWS CLI v2, kubectl, Helm 3, Git, Docker (for the local test)
- A GitHub repo (or any Git host Jenkins can reach)

## Step-by-step

### 1. Test locally (no AWS)
```bash
docker compose up --build        # open http://localhost:8080
(cd app/backend && npm test)     # unit tests
```

### 2. Put it in Git
```bash
git init && git add . && git commit -m "Initial commit"
git branch -M main
git remote add origin https://github.com/<you>/eks-demo-app.git
git push -u origin main
```

### 3. Terraform stack 0 — state bucket
```bash
cd terraform/00-state-backend
terraform init
terraform apply -var="bucket_name=<globally-unique-name>"
```
Then replace `REPLACE_WITH_STATE_BUCKET` in `terraform/01-jenkins/versions.tf` and `terraform/02-eks/versions.tf`
with that bucket name (or pass `-backend-config="bucket=..."` on `init`).

### 4. Terraform stack 1 — Jenkins controller + ECR
```bash
cd ../01-jenkins
cp terraform.tfvars.example terraform.tfvars     # set jenkins_allowed_cidrs to YOUR_IP/32
terraform init
terraform apply
```
Note the outputs: `jenkins_url`, `jenkins_role_arn`, `ecr_repository_urls`.

### 5. Configure Jenkins (wait ~5 minutes for the bootstrap script)
1. Get the unlock password (no SSH needed — uses SSM Session Manager; requires the AWS Session Manager plugin locally):
   `aws ssm start-session --target <instance-id>` then `sudo cat /var/lib/jenkins/secrets/initialAdminPassword`
2. Open `jenkins_url`, unlock, **Install suggested plugins**, create the admin user.
3. Verify tools on the box: `docker --version; aws --version; kubectl version --client; helm version; terraform version`
   (if `docker` permission is denied for the `jenkins` user, run `sudo systemctl restart jenkins`).
4. Create a pipeline job: **New Item → Pipeline** (or Multibranch Pipeline) → *Pipeline script from SCM* → your Git URL →
   branch `main` → script path `Jenkinsfile`.
5. Optional webhook: GitHub repo → Settings → Webhooks → `http://<jenkins-ip>:8080/github-webhook/` (install the GitHub plugin),
   or simply enable *Poll SCM* (`H/5 * * * *`).

### 6. Terraform stack 2 — EKS (takes ~15 minutes)
```bash
cd ../02-eks
cp terraform.tfvars.example terraform.tfvars     # paste jenkins_role_arn from step 4
terraform init
terraform apply
aws eks update-kubeconfig --name demo-eks --region ap-southeast-2
kubectl get nodes
kubectl -n kube-system get deployment aws-load-balancer-controller
```

### 7. Run the pipeline
Click **Build Now** in Jenkins. It will test, build both images, push to ECR, and run
`helm upgrade --install --atomic` into namespace `demo-app`.

### 8. Verify
```bash
kubectl -n demo-app get pods,svc,ingress
kubectl -n demo-app get ingress demo-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```
Open that hostname in a browser (ALB provisioning takes 2–3 min). The footer shows which backend pod
answered — refresh a few times to see requests spread across replicas.

### 9. Make a change and watch CI/CD
Edit a price in `app/backend/src/data.js` (and the matching test if needed), commit, push. Jenkins builds a new
tag (`<build>-<git-sha>`) and Helm performs a zero-downtime rolling update. Roll back with `helm rollback demo-app`.

## Cleanup (order matters — avoids orphaned ALBs/ENIs blocking VPC deletion)
```bash
helm uninstall demo-app -n demo-app          # lets the controller delete the ALB first
cd terraform/02-eks && terraform destroy
cd ../01-jenkins   && terraform destroy
# 00-state-backend has prevent_destroy; empty and remove the bucket manually when you're fully done
```

## Cost note
EKS control plane (~$0.10/hr) + NAT gateway + 2× t3.medium nodes + Jenkins t3.medium all bill while running.
Destroy the EKS stack when you are not practising.

## Troubleshooting
- **Ingress has no ADDRESS**: check `kubectl -n kube-system logs deploy/aws-load-balancer-controller`; confirm subnet tags and IAM role.
- **`helm`/`kubectl` unauthorized from Jenkins**: `jenkins_role_arn` was not set in stack 02 — set it and re-apply.
- **ImagePullBackOff**: image repository/tag wrong, or node role lacks ECR read (managed node groups include it by default).
- **Jenkins `docker: permission denied`**: restart Jenkins so the `docker` group membership takes effect.
- **Terraform state lock errors**: needs Terraform >= 1.10 for `use_lockfile`; otherwise switch the backend to a DynamoDB lock table.

## Security hardening to do next
- Put Jenkins behind HTTPS (ALB + ACM, or nginx reverse proxy) and restrict the SG to a VPN/office CIDR.
- Replace `attach_admin_policy` with a least-privilege policy; restrict `cluster_endpoint_public_access_cidrs`.
- Add image scanning gates (Trivy) and pin Helm/Terraform provider versions with committed lock files.
- Consider Argo CD for GitOps-style deploys instead of `helm upgrade` from Jenkins.
