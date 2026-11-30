# Maintainer Binu Udayakumar

# import config.
# You can change the default config with `make cnf="config_special.env" build`
# use build_staging.env for staging server (local too)

### WARNING ### PUBLIC-REPO ##########

# Optional environmental variables
cnf ?= .env

GITHUB_TOKEN=""
REPO=binuud
APP_NAME ?= avatar

CONSCIOUS_SERVER_BUILD_HASH = fddeea9
BUILD_VER ?= v0.1.7
DOCKER_HUB_TAG ?= $(BUILD_VER)

GOLANG_IMAGE=golang:1.27.2

TAGGED_NAME = $(REPO)/$(APP_NAME)

MULTI_PLATFORM_DOCKER = --platform=linux/amd64,linux/arm64

## override any variable with .local.env
include $(cnf)
export $(shell sed 's/=.*//' $(cnf))


# HELP
# This will output the help for each task
# thanks to https://marmelab.com/blog/2016/02/29/auto-documented-makefile.html

# we have a directory named vendor
# force make to run target vendor
.PHONY: help vendor

help: ## This help.
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.DEFAULT_GOAL := help

build: build-ui ## Build the avatar server binary, with embedded static html files
	go build -o dist/avatar cmd/avatar/main.go 

build-docker: ## Build docker image - multi platform
	docker build --build-arg BUILD_VER=$(BUILD_VER) $(MULTI_PLATFORM_DOCKER) -t $(REPO)/$(APP_NAME) -f deployment/Dockerfile .

build-ui: ## build ui image, and copy distribution file to ./ui folder
	cd ../avatar-dev-ui && make build
	rm -rf cmd/avatar/ui/*
	cp -R ../avatar-dev-ui/dist/avatar-dev-ui/browser/ cmd/avatar/ui/

deploy: ## Deploy all images to docker hub
	@echo "====================> Pushing image to dockerhub (PUBLIC) ."
#	echo "$DOCKER_TOKEN" | docker login -u myuser --password-stdin
## @docker login --username=$(DOCKER_HUB_USER) --password="$(DOCKER_HUB_PASSWD)"
	docker tag $(REPO)/${APP_NAME} $(REPO)/${APP_NAME}:$(DOCKER_HUB_TAG)
	docker push $(REPO)/${APP_NAME}:$(DOCKER_HUB_TAG)

deploy-latest: ## deploy current tag as latest
	docker tag $(REPO)/${APP_NAME} $(REPO)/${APP_NAME}:latest
	docker push $(REPO)/${APP_NAME}:latest	

copy-avatars: ## copy avatars from conscious project
## temporary fix
	rm -rf ./dataVolume/avatars/*
	rm -rf ./dataVolume/avatarStore/*
	cp ../avatar-conscious/dataVolume/avatars/* ./dataVolume/avatars/
	cp -R ../avatar-conscious/dataVolume/avatarStore/* ./dataVolume/avatarStore/
	cp -R ../avatar-conscious/dataVolume/static/avatarStore/* ./dataVolume/static/avatarStore/

vendor: ## go vendor and tidy
# 	go get -u ./...
	go get -u github.com/binuud/avatar-conscious@$(CONSCIOUS_SERVER_BUILD_HASH)
	go mod tidy
	go mod vendor	

run: ## Run server, UI accessible in http://localhost:9080/
	./scripts/runAvatar.sh

run-container: ## Run the docker image
	docker run --rm -it -v ./dataVolume:/dataVolume -e FILE_STORE_PATH=/dataVolume -p 9090:9090 -p 9080:9080 $(REPO)/$(APP_NAME) 

test-dist-binary: ## Run the distribution binary, UI accessible in http://localhost:9080/
	./dist/avatar_darwin_arm64_v8.0/avatar
#./scripts/runAvatarBinary.sh

test: ## Run tests
	go test -v ./pkg/...	

release: ## for releasing the package
## comments for reference
# git tag -a v0.1.0 -m "Release COMMENT"
# git push -u origin [version]
# delete:packages, project, repo, workflow, write:packages
# export GITHUB_TOKEN="$(GITHUB_TOKEN)" make release
# 	export GITHUB_TOKEN="$(GITHUB_TOKEN)" make release
	ifndef GITHUB_TOKEN
		$(error GITHUB_TOKEN is undefined)
	endif
	goreleaser release --clean

release-check: build-ui vendor ## run release build, but do not publish
	rm -rf dist/*
	goreleaser check
	goreleaser release --snapshot --clean	
#	goreleaser release --skip=publish ---clean	

run-mock-server: ## run the mock server, mocks http get, post requests, without an actual server
	go run github.com/smeshkov/gomock/cmd/app@latest -mock ./mockServer/mock.json	

run-docker: ## run docker container
	docker volume create avatarVol
	docker volume create modelCacheVol
	docker run --rm --name avatar-container --mount source=avatarVol,target=/dataVolume \
	--mount source=modelCacheVol,target=/modelCache \
  -p 9090:9090 -p 9080:9080 binuud/avatar:latest	