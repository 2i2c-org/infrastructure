local costTags = import 'cost-tags.jsonnet';
local escapeName(name) = std.strReplace(name, '.', '-');
local lowerCaseLetter(i) = std.char(97 + i);
// Build 63-char (max) name with untouched generation.
local buildName(parts, generation) = std.join('-', parts)[:63 - 1 - std.length(generation)] + '-' + generation;
local defaultCostTagsScheme = costTags.buildDefaultCostTags(enableLegacyScheme=true);

{
  /**
   Create a managed nodegroup config that can autoscale from 0.

   Parameters:
   - clusterName [string]: Name of the EKS cluster this nodeGroup is for
   - namePrefix [string]:
   - instanceType [string, array[string]]: Type of instance(s) this nodeGroup should contain
   - availabilityZones [array[string]]: List of AZs this nodeGroup should span
   - generation [string]:
   - minSize [int]: Minimum number of nodes. Also sets desiredCapacity
   - maxSize [int]: Maximum number of nodes
   - extraLabels [dict[string, string]]: Extra labels to add to nodes in this nodeGroup
   - extraTaints [array[dict[string, string]]]: Extra taints to add to nodes in this nodeGroup.
                                                List of dicts with keys 'key', 'value', 'effect'
   - extraTags [dict[string, string]]: Extra resource tags to add to EC2 instances spawned by this nodeGroup
   - extraKubeletConfig [dict[string, any]]: Extra kubelet configuration
   */
  makeNodeGroup(
    clusterName,
    namePrefix,
    instanceType,
    availabilityZones,
    generation,
    minSize,
    maxSize,
    extraLabels={},
    extraTaints=[],
    extraTags={},
    extraKubeletConfig=null,
    spot=false,
    costTagsScheme=defaultCostTagsScheme,
  ):: {
    /**
     Generate EC2 resource tags representing node labels that cluster autoscaler's autodiscovery understands
     https://github.com/kubernetes/autoscaler/tree/master/cluster-autoscaler/cloudprovider/aws#auto-discovery-setup
     */
    local makeCaLabelTags(labels) = {
      ['k8s.io/cluster-autoscaler/node-template/label/%s' % key]: labels[key]
      for key in std.objectFields(labels)
    },
    /**
     Generate EC2 resource tags representing node taints that cluster autoscaler's autodiscovery understands
     https://github.com/kubernetes/autoscaler/tree/master/cluster-autoscaler/cloudprovider/aws#auto-discovery-setup
     */
    local makeCaTaintTags(taints) = {
      ['k8s.io/cluster-autoscaler/node-template/taint/%s' % taint.key]: '%s:%s' % [taint.value, taint.effect]
      for taint in taints
    },
    /*
    Private field saving the generation so withNodeGroupConfigOverride can filter on generation
    */
    _generation:: generation,

    /**
    Construct the name of the nodegroup based on the *prefix*
     */
    // Include name prefix, escaped instance type (because names can't have .)
    // and name generation
    local instanceTypes = if std.isString(instanceType) then [instanceType] else instanceType,
    name: buildName(
      [
        namePrefix,
      ] + std.map(escapeName, instanceTypes) + [if spot then 'spot'],
      generation,
    ),
    availabilityZones: availabilityZones,
    minSize: minSize,
    maxSize: maxSize,
    desiredCapacity: minSize,
    // For multiple instance types, we need to set the instanceTypes key
    [if std.isString(instanceType) then 'instanceType' else 'instanceTypes']: instanceType,
    volumeSize: 80,
    amiFamily: 'AmazonLinux2023',
    nodeRepairConfig: {
      enabled: true,
    },
    labels: {
      [if std.isString(instanceType) then 'node.kubernetes.io/instance-type']: instanceType,
      '2i2c/node-group-generation': generation,
    } + extraLabels,
    taints: extraTaints,
    tags: makeCaLabelTags(self.labels) + makeCaTaintTags(self.taints) + costTags.buildClusterCostTags(costTagsScheme, clusterName) + extraTags,
    [if spot then 'spot']: true,
  } + (
    // Allow custom kubelet config
    if std.type(extraKubeletConfig) == 'null' then {} else
      {
        overrideBootstrapCommand: std.manifestYamlDoc(
          {
            apiVersion: 'node.eks.aws/v1alpha1',
            kind: 'NodeConfig',
            spec: {
              kubelet: {
                config: extraKubeletConfig,
              },
            },
          },
          quote_keys=false
        ),
      }
  ),

  makeCoreNodeGroup(
    clusterName,
    instanceType,
    availabilityZones,
    generation,
    minSize,
    maxSize,
    extraTags={},
    costTagsScheme=defaultCostTagsScheme,
  ):: $.makeNodeGroup(
    clusterName=clusterName,
    namePrefix='core',
    instanceType=instanceType,
    availabilityZones=availabilityZones,
    extraLabels={
      'hub.jupyter.org/node-purpose': 'core',
      'k8s.dask.org/node-purpose': 'core',
    },
    extraTags=costTags.buildCoreNodeGroupCostTags(costTagsScheme) + extraTags,
    minSize=minSize,
    maxSize=maxSize,
    generation=generation,
    costTagsScheme=costTagsScheme,
  ) + {
    iam: {
      withAddonPolicies: {
        // So autoscaler can run here with regular IAM access
        // TODO: Migrate that to IRSA
        autoScaler: true,
      },
    },
    _kind:: 'core',
  },
  makeNotebookCPUNodeGroup(
    clusterName,
    hubName,
    instanceType,
    availabilityZones,
    generation,
    minSize,
    maxSize,
    extraLabels={},
    extraTaints=[],
    extraTags={},
    spot=false,
    costTagsScheme=defaultCostTagsScheme,
  ):: $.makeNodeGroup(
    clusterName,
    'nb-%s' % [hubName],
    availabilityZones=availabilityZones,
    instanceType=instanceType,
    generation=generation,
    minSize=minSize,
    maxSize=maxSize,
    spot=spot,
    extraLabels={
      'hub.jupyter.org/node-purpose': 'user',
      '2i2c/hub-name': hubName,
    } + extraLabels,
    extraTaints=[
      {
        key: 'hub.jupyter.org_dedicated',
        value: 'user',
        effect: 'NoSchedule',
      },
      {
        key: 'hub.jupyter.org/dedicated',
        value: 'user',
        effect: 'NoSchedule',
      },
    ] + extraTaints,
    extraTags=costTags.buildNotebookNodeGroupCostTags(costTagsScheme, hubName) + extraTags,
    extraKubeletConfig={
      singleProcessOOMKill: true,
    },
    costTagsScheme=costTagsScheme,
  ) + {
    _kind:: 'notebook',
    _hubName:: hubName,
  },
  makeNotebookGPUNodeGroup(
    clusterName,
    hubName,
    instanceType,
    availabilityZones,
    gpuCount,
    gpuType,
    generation,
    minSize,
    maxSize,
    extraLabels={},
    extraTaints=[],
    extraTags={},
    spot=false,
    costTagsScheme=defaultCostTagsScheme,
  ):: $.makeNotebookCPUNodeGroup(
    clusterName=clusterName,
    hubName=hubName,
    instanceType=instanceType,
    availabilityZones=availabilityZones,
    generation=generation,
    minSize=minSize,
    maxSize=maxSize,
    spot=spot,
    extraLabels={
      '2i2c/has-gpu': 'true',
      [if std.isString(instanceType) then 'k8s.amazonaws.com/accelerator']: gpuType,
    } + extraLabels,
    extraTags={
      'k8s.io/cluster-autoscaler/node-template/resources/nvidia.com/gpu': std.toString(gpuCount),
    } + extraTags,
    extraTaints=[
      {
        key: 'nvidia.com/gpu',
        value: 'present',
        effect: 'NoSchedule',
      },
    ] + extraTaints,
    costTagsScheme=costTagsScheme,
  ) + (
    // Turn off fabric on GPU nodes, as they are not nvswitch devices
    if gpuType == 'nvidia-tesla-t4' then {
      preBootstrapCommands: [
        'systemctl disable --now nvidia-fabricmanager.service || true',
        'systemctl mask nvidia-fabricmanager.service || true',
      ],
    } else {}
  ),
  makeDaskNodeGroup(
    clusterName,
    hubName,
    instanceType,
    availabilityZones,
    generation,
    minSize,
    maxSize,
    extraLabels={},
    extraTaints=[],
    extraTags={},
    spot=true,
    costTagsScheme=defaultCostTagsScheme,
  ):: $.makeNodeGroup(
        clusterName,
        'dask-%s' % [hubName],
        availabilityZones=availabilityZones,
        instanceType=instanceType,
        generation=generation,
        minSize=minSize,
        maxSize=maxSize,
        spot=spot,
        extraLabels={
          'k8s.dask.org/node-purpose': 'worker',
          '2i2c/hub-name': hubName,
        } + extraLabels,

        extraTaints=[
          {
            key: 'k8s.dask.org_dedicated',
            value: 'worker',
            effect: 'NoSchedule',
          },
          {
            key: 'k8s.dask.org/dedicated',
            value: 'worker',
            effect: 'NoSchedule',
          },
        ] + extraTaints,
        extraTags=costTags.buildDaskNodeGroupCostTags(costTagsScheme, hubName) + extraTags,
        extraKubeletConfig={
          singleProcessOOMKill: true,
        },
        costTagsScheme=costTagsScheme,
      ) +
      {
        _kind:: 'dask-worker',
        _hubName:: hubName,
      },
  /**
   Create a valid eksctl Cluster configuration

   Arguments:
   - name [string]: Name of the EKS cluster
   - region [string]: Region the cluster should live in
   - nodeAz [string]: Primary zone the cluster should live in
   - version [string]: Version of EKS control plane + new nodegroups
   - coreNodeInstanceType [string]: Instance Type to be used for core nodes
   - notebookCPUInstanceTypes
   */
  makeCluster(
    name,
    region,
    nodeAz,
    version,
    hubs,
    coreNodeInstanceType,
    notebookCPUInstanceTypes,
    notebookGPUNodeGroups=[],
    daskInstanceTypes=[],
    nodeGroupGenerations=[],
    regionSize=3,
    extraTags={},
    extraAddons=[],
    costTagsScheme=defaultCostTagsScheme,
  ):: {
    apiVersion: 'eksctl.io/v1alpha5',
    kind: 'ClusterConfig',
    local clusterTags = costTags.buildClusterCostTags(costTagsScheme, name) + extraTags,
    metadata+: {
      name: name,
      region: region,
      version: version,
      tags+: clusterTags,
    },
    availabilityZones: ['%s%s' % [region, lowerCaseLetter(i)] for i in std.range(0, regionSize - 1)],
    iam: {
      withOIDC: true,
    },
    cloudWatch: {
      clusterLogging: {
        enableTypes: ['audit', 'api', 'controllerManager', 'scheduler'],
        logRetentionInDays: 7,
      },
    },
    addons: [
      { version: 'latest', tags: clusterTags } + addon
      for addon in
        [
          { name: 'coredns' },
          { name: 'kube-proxy' },
          // Required for node autorepair
          { name: 'eks-node-monitoring-agent' },
          {
            name: 'vpc-cni',
            attachPolicyARNs: ['arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy'],
            // https://github.com/aws/amazon-vpc-cni-k8s/blob/HEAD/charts/aws-vpc-cni/values.yaml
            configurationValues: |||
              enableNetworkPolicy: "false"
            |||,
          },
          {
            name: 'aws-ebs-csi-driver',
            wellKnownPolicies: {
              ebsCSIController: true,
            },
            // We enable detailed metrics collection to watch for issues with
            // jupyterhub-home-nfs
            // https://github.com/kubernetes-sigs/aws-ebs-csi-driver/blob/HEAD/charts/aws-ebs-csi-driver/values.yaml
            configurationValues: |||
              defaultStorageClass:
                  enabled: true
              controller:
                  enableMetrics: true
              node:
                  enableMetrics: true
            |||,
          },
        ] + extraAddons
    ],
    managedNodeGroups: [
      $.makeCoreNodeGroup(
        name,
        coreNodeInstanceType,
        availabilityZones=[nodeAz],
        generation=generation,
        minSize=1,
        // We only want 1 core node running.
        // For clusters where we want more, it should be a manual override
        maxSize=1,
        extraTags=extraTags,
        costTagsScheme=costTagsScheme,
      )
      for generation in nodeGroupGenerations
    ] + [
      $.makeNotebookCPUNodeGroup(
        clusterName=name,
        availabilityZones=[nodeAz],
        hubName=hubName,
        instanceType=instanceType,
        generation=generation,
        minSize=0,
        maxSize=100,
        extraTags=extraTags,
        extraLabels={ 'k8s.dask.org/node-purpose': 'scheduler' },
        costTagsScheme=costTagsScheme,
      )
      for hubName in hubs
      for instanceType in notebookCPUInstanceTypes
      for generation in nodeGroupGenerations
    ] + [
      $.makeNotebookGPUNodeGroup(
        clusterName=name,
        // Default to having GPUs spawn across zones, to increase
        // availability at the cost of some network latency + cross
        // zone traffic costs
        availabilityZones=self.availabilityZones,
        hubName=hubName,
        instanceType=gpuConfig.instanceType,
        gpuCount=std.get(gpuConfig, 'gpuCount', 1),
        gpuType=std.get(gpuConfig, 'gpuType', 'nvidia-tesla-t4'),
        spot=std.get(gpuConfig, 'spot', false),
        extraLabels=std.get(gpuConfig, 'extraLabels', {}),
        generation=generation,
        minSize=0,
        maxSize=10,
        extraTags=extraTags,
        costTagsScheme=costTagsScheme,
      )
      for hubName in hubs
      for gpuConfig in notebookGPUNodeGroups
      for generation in nodeGroupGenerations
    ] + [
    ] + [
      $.makeDaskNodeGroup(
        clusterName=name,
        availabilityZones=[nodeAz],
        hubName=hubName,
        instanceType=instanceType,
        generation=generation,
        minSize=0,
        maxSize=100,
        extraTags=extraTags,
        costTagsScheme=costTagsScheme,
      )
      for hubName in hubs
      for instanceType in daskInstanceTypes
      for generation in nodeGroupGenerations
    ],
  },
  withNodeGroupConfigOverride(
    clusterConfig,
    kind=null,
    hubName=null,
    generation=null,
    instanceType=null,
    overrides={}
  ):: clusterConfig {
    managedNodeGroups: [
      if (kind == null || ng._kind == kind) && (generation == null || ng._generation == generation) && (hubName == null || std.get(ng, '_hubName', '') == hubName) && (instanceType == null || (if std.objectHas(ng, 'instanceType') then ng.instanceType == instanceType else std.contains(ng.instanceTypes, instanceType)))
      then ng + overrides
      else ng
      for ng in clusterConfig.managedNodeGroups
    ],
  },
}
