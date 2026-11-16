# Small helpers only. Each target does ONE thing - the tutorial steps
# themselves are run by hand so you can see what each one does.

REGION := eu-west-2

.PHONY: help whoami fmt ecr-login status

help:      ## List the targets
	@grep -E '^[a-z-]+:.*##' Makefile | sed 's/:.*## /\t/'

whoami:    ## Show which AWS identity each profile resolves to
	@for p in claude-ro claude-rw tam-admin; do \
		printf '%-10s ' $$p; \
		aws sts get-caller-identity --profile $$p --query Arn --output text; \
	done

fmt:       ## Format every Terraform file in the repo
	terraform fmt -recursive

ecr-login: ## Log docker in to your ECR registry (valid for 12 hours)
	aws ecr get-login-password --profile claude-rw --region $(REGION) | \
		docker login --username AWS --password-stdin \
		$$(aws sts get-caller-identity --profile claude-rw --query Account --output text).dkr.ecr.$(REGION).amazonaws.com

status:    ## Show the DNS weights and what each colour is running
	@AWS_PROFILE=claude-ro scripts/status.sh
