{
  local singleton(condition, value) = if condition then [value] else [],
  buildDefaultCostTags(enableLegacyScheme):: {
    managedBy: if enableLegacyScheme then ['ManagedBy'] else [],
    clusterName: singleton(enableLegacyScheme, '2i2c.org/cluster-name') + ['JHCM:ClusterName'],
    hubName: singleton(enableLegacyScheme, '2i2c:hub-name') + ['JHCM:HubName'],
    nodePurpose: singleton(enableLegacyScheme, '2i2c:node-purpose') + ['JHCM:Purpose'],
  },
  /**
   Adapt external cost tags into the internal representation.

   Parameters:
   - clusterName [string]: Aliases for JHCM:ClusterName
   - hubName [string]: Aliases for JHCM:HubName
   - purpose [string]: Aliases for JHCM:Purpose
   */
  adaptExternalCostTags(clusterName=[], hubName=[], purpose=[]):: {
    clusterName+: clusterName,
    hubName+: hubName,
    nodePurpose+: purpose,
  },
  buildClusterCostTags(scheme, clusterName):: {
    [key]: '2i2c'
    for key in scheme.managedBy
  } + {
    [key]: clusterName
    for key in scheme.clusterName
  },
  buildCoreNodeGroupCostTags(scheme):: {
    [key]: 'core'
    for key in scheme.nodePurpose
  },
  buildNotebookNodeGroupCostTags(scheme, hubName):: {
    [key]: 'user'
    for key in scheme.nodePurpose
  } + {
    [key]: hubName
    for key in scheme.hubName
  },
  buildDaskNodeGroupCostTags(scheme, hubName):: {
    // Backwards-compatible alaias for dask-worker purpose
    [key]: if key == '2i2c:node-purpose' then 'worker' else 'dask-worker'
    for key in scheme.nodePurpose
  } + {
    [key]: hubName
    for key in scheme.hubName
  },
}
