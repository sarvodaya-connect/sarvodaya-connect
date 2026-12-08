/**
 * Issue #277: where a notification opens, straight from the shared contract
 * (packages/api-contracts/src/notifications.ts). That file has no runtime
 * imports, so the dashboard build can load it directly.
 */
export {
  isInternalPath,
  notificationDestination,
  type NotificationDestination,
} from "../../../../packages/api-contracts/src/notifications";
