SHELL=/bin/bash
export PATH:=$(PWD)/bin:$(PATH)

LENIENT=1
export LENIENT

FAI_CD_LIVE_OPTS=
export FAI_CD_LIVE_OPTS

FAI_VERSION=6.6

BUILDDIR=build
FAI_CONFIG_DIR=$(PWD)/../fai
FAI_CONFIG_SRC=file://$(FAI_CONFIG_DIR)
FAI_CONFIG=$(BUILDDIR)/fai-config
FAI_ETC_BASE=fai-etc-dir
FAI_ETC=$(BUILDDIR)/$(FAI_ETC_BASE)
NFSROOT=$(BUILDDIR)/nfsroot
FAI_CD=$(BUILDDIR)/fai-cd.iso
FAI_CD_MIRROR=$(BUILDDIR)/fai-cd-mirror.iso
MIRROR=$(BUILDDIR)/mirror
LOCAL_MIRROR=
-include local-mirror.mk

IMAGE_TAG=trixie-fai-$(FAI_VERSION)
DOCKER_IMAGE=slspeek/fai-builder:$(IMAGE_TAG)
DOCKER_CMD=docker run --rm --privileged -it \
	-e FAI_CD_LIVE_OPTS=$(FAI_CD_LIVE_OPTS) \
	-v $(PWD)/$(FAI_CONFIG):/var/lib/fai/config \
	-v $(PWD)/$(MIRROR):/var/lib/fai/mirror \
	-v $(PWD)/$(FAI_ETC):/etc/fai \
	-v $(PWD):/opt/fai-cmds \
	-v $(PWD)/build/logs:/var/log/fai \
	-v/tmp:/tmp $(DOCKER_IMAGE)

.PHONY: clean init profiles

.PRECIOUS: $(BUILDDIR)/live-%.iso-dirinstall $(BUILDDIR)/live-%.iso $(FAI_CD) $(FAI_CD_MIRROR) $(MIRROR)

clean:
	sudo rm -rf $(BUILDDIR)

init:
	sudo apt-get update
	sudo apt-get install --yes \
		virtinst \
		virt-viewer \
		squashfs-tools \
		libvirt-daemon 

profiles: $(FAI_CONFIG)
	@get-profiles.sh $(FAI_CONFIG) | sort

.ONESHELL:
$(MIRROR): $(FAI_CONFIG) $(FAI_ETC)
	DEFAULT_CLASSES=(NONFREE GRUB_EFI GRUB_PC AMD64)
	ALL_CLASSES_WITH_PACAKGES=$$(\
		(for C in $${DEFAULT_CLASSES[@]}; do\
		  echo $$C;\
	    done; \
		find $(FAI_CONFIG)/package_config -type f -printf '%f\n')|grep -v .gpg|sort -u)
	EXCLUDED_CLASSES=(FIREFOX GOOGLE_CHROME MATTERMOST SPOTIFY VSCODE ELEMENT)
	MIRROR_CLASSES=$$(for CLASS in $$ALL_CLASSES_WITH_PACAKGES; do \
		if  ! [[ " $${EXCLUDED_CLASSES[@]} " =~ " $${CLASS} " ]]; then
			echo $$CLASS;
		fi
	done|tr '\n' ','|sed 's/,$$//')
	echo "Mirroring classes: $$MIRROR_CLASSES"
	$(DOCKER_CMD) fai-mirror -c$$MIRROR_CLASSES -v -GIm1 /var/lib/fai/mirror
	sudo touch $(MIRROR)

$(FAI_CONFIG): $(shell find $(FAI_CONFIG_DIR) -type f)
	@mkdir -p $(BUILDDIR)
	@rm -rf $(FAI_CONFIG) || true
	@cp -rp ${FAI_CONFIG_DIR} $(FAI_CONFIG)
	@touch $(FAI_CONFIG)

$(FAI_CD):  $(FAI_CONFIG) $(NFSROOT)
	@echo "Creating FAI CD ISO..."
	$(DOCKER_CMD) fai-cd -f -M $(FAI_CD)

$(FAI_CD_MIRROR):  $(FAI_CONFIG) $(NFSROOT) $(MIRROR)
	@echo "Creating FAI CD Mirror ISO..."
	$(DOCKER_CMD) fai-cd -f -m /var/lib/fai/mirror $(FAI_CD_MIRROR)

$(FAI_ETC): $(shell find $(FAI_ETC_BASE) -type f)
	@echo "Copying FAI etc directory..."
	mkdir -p $(BUILDDIR)
	rm -rf $(FAI_ETC) || true
	cp -r $(FAI_ETC_BASE) $(BUILDDIR)/
	if [ -n "$(LOCAL_MIRROR)" ]; then \
		sed -i 's/deb.debian.org/$(LOCAL_MIRROR)/;s/security.debian.org/$(LOCAL_MIRROR)/' $(FAI_ETC)/nfsroot.conf $(FAI_ETC)/apt/sources.list; \
	fi

$(NFSROOT): $(FAI_ETC)
	@echo "Make NFS root directory..."	
	$(DOCKER_CMD) fai-make-nfsroot -N -f

$(BUILDDIR)/live-%.iso-dirinstall: $(FAI_CONFIG) $(FAI_ETC) $(NFSROOT)
	@echo "Performing $* dirinstall..."
	$(DOCKER_CMD) bin/dirinstall.sh "$*" DUTCH $(FAI_CONFIG) $(BUILDDIR)

$(BUILDDIR)/live-%.iso: $(BUILDDIR)/live-%.iso-dirinstall
	@echo "Creating $* live ISO..."
	$(DOCKER_CMD) bin/create-live-iso.sh "$*" $(BUILDDIR)

test-$(BUILDDIR)/live-%.iso: $(BUILDDIR)/live-%.iso
	@echo "Testing live-$*.iso"
	test-iso.sh -l -i "$(BUILDDIR)/live-$*.iso"

test-$(FAI_CD): $(FAI_CD)
	@echo "Testing $(FAI_CD)"
	test-iso.sh -i $(FAI_CD)

test-$(FAI_CD_MIRROR): $(FAI_CD_MIRROR)
	@echo "Testing $(FAI_CD_MIRROR)"
	test-iso.sh -i $(FAI_CD_MIRROR)

test-legacy-$(BUILDDIR)/live-%.iso: $(BUILDDIR)/live-%.iso
	@echo "Testing live-$*.iso"
	test-iso.sh -b -l -i "$(BUILDDIR)/live-$*.iso"

test-legacy-$(FAI_CD): $(FAI_CD)
	@echo "Testing $(FAI_CD)"
	test-iso.sh -b -i $(FAI_CD)

test-legacy-$(FAI_CD_MIRROR): $(FAI_CD_MIRROR)
	@echo "Testing $(FAI_CD_MIRROR)"
	test-iso.sh -b -i $(FAI_CD_MIRROR)

.ONESHELL:
all-live-isos:
	@for PROFILE in $$($(MAKE) --no-print-directory profiles| cut -d: -f1); do 
		echo "Building live-$$PROFILE.iso"
		if [ "$$PROFILE" = "gnome-compleet" ]; then 
			$(MAKE) "$(BUILDDIR)/live-$$PROFILE.iso" FAI_CD_LIVE_OPTS="-s1000" || exit 1; 
		else 
			$(MAKE) "$(BUILDDIR)/live-$$PROFILE.iso" || exit 1;
		fi 
	done

all: $(FAI_CD) $(FAI_CD_MIRROR) all-live-isos
