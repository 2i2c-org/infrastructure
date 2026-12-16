local cluster = import './libsonnet/cluster.jsonnet';

local c = cluster.withNodeGroupConfigOverride(
  cluster.withNodeGroupConfigOverride(
    cluster.withNodeGroupConfigOverride(
      cluster.makeCluster(
        name='earthscope',
        region='us-east-2',
        nodeAz='us-east-2a',
        version='1.36',
        coreNodeInstanceType='r8i-flex.large',
        notebookCPUInstanceTypes=[
          'r5.xlarge',
          'r5.4xlarge',
          'r5.16xlarge',
        ],
        daskInstanceTypes=[
          // Allow for a range of spot instance types
          [
            'r5.4xlarge',
            'r6i.4xlarge',
            'r7i.4xlarge',
            'r8i.4xlarge',
            'r8i-flex.4xlarge',
          ],
        ],
        hubs=['staging', 'prod', 'binder'],
        notebookGPUNodeGroups=[
          {
            instanceType: 'g4dn.xlarge',
          },
        ],
        // FIXME: once there are no users on the older generation nodes, delete them with:
        // eksctl delete nodegroup --config-file=$cluster.eksctl.yaml --only-missing --approve
        nodeGroupGenerations=['a']
      ),
      // Add provenence of resources
      overrides={
        tags+: {
          'earthscope:application:name': 'geolab',
          'earthscope:application:owner': 'research-onramp-to-the-cloud',
        },
      }
    ),
    kind='notebook',
    overrides={
      // 80 GiB reserved + 4*20GiB (four users)
      volumeSize: 160,
      // Ensure that /tmp is faster
      volumeIOPS: 10000,
      volumeThroughput: 590,
    }
  )
);
c
