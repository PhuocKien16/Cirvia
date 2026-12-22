<script setup lang="ts">
import { computed, type Component } from 'vue'
import {
  Activity,
  AlertCircle,
  AlertTriangle,
  ArrowRight,
  Bell,
  CheckCircle2,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Clock,
  Download,
  ExternalLink,
  Eye,
  FileCheck2,
  FileText,
  Filter,
  FlaskConical,
  Flag,
  History,
  Home,
  Inbox,
  Info,
  LayoutDashboard,
  Lock,
  LogOut,
  Menu,
  MessageSquare,
  Moon,
  MoreHorizontal,
  MoreVertical,
  PanelLeftClose,
  PanelLeftOpen,
  Pencil,
  RefreshCw,
  RotateCcw,
  Scale,
  Search,
  Server,
  Settings,
  Shield,
  ShieldAlert,
  ShieldCheck,
  SlidersHorizontal,
  Sparkles,
  Sun,
  Trash2,
  Unlock,
  UserCheck,
  Users,
  X,
  XCircle
} from 'lucide-vue-next'

export type AdminIconName =
  | 'dashboard'
  | 'home'
  | 'users'
  | 'user-check'
  | 'posts'
  | 'comments'
  | 'reports'
  | 'moderation'
  | 'appeals'
  | 'audit'
  | 'search'
  | 'filter'
  | 'sliders'
  | 'refresh'
  | 'rotate'
  | 'settings'
  | 'bell'
  | 'eye'
  | 'edit'
  | 'trash'
  | 'lock'
  | 'unlock'
  | 'download'
  | 'logout'
  | 'sun'
  | 'moon'
  | 'shield'
  | 'shield-check'
  | 'shield-alert'
  | 'check'
  | 'alert'
  | 'warning'
  | 'info'
  | 'x-circle'
  | 'clock'
  | 'chevron-left'
  | 'chevron-right'
  | 'chevron-down'
  | 'arrow-right'
  | 'external-link'
  | 'sparkles'
  | 'flask'
  | 'activity'
  | 'server'
  | 'inbox'
  | 'file-check'
  | 'menu'
  | 'panel-close'
  | 'panel-open'
  | 'more'
  | 'more-v'
  | 'x'

const props = withDefaults(
  defineProps<{
    name: AdminIconName
    size?: number
    strokeWidth?: number
  }>(),
  {
    size: 18,
    strokeWidth: 1.9
  }
)

const ICON_MAP: Record<AdminIconName, Component> = {
  dashboard: LayoutDashboard,
  home: Home,
  users: Users,
  'user-check': UserCheck,
  posts: FileText,
  comments: MessageSquare,
  reports: Flag,
  moderation: Sparkles,
  appeals: Scale,
  audit: History,
  search: Search,
  filter: Filter,
  sliders: SlidersHorizontal,
  refresh: RefreshCw,
  rotate: RotateCcw,
  settings: Settings,
  bell: Bell,
  eye: Eye,
  edit: Pencil,
  trash: Trash2,
  lock: Lock,
  unlock: Unlock,
  download: Download,
  logout: LogOut,
  sun: Sun,
  moon: Moon,
  shield: Shield,
  'shield-check': ShieldCheck,
  'shield-alert': ShieldAlert,
  check: CheckCircle2,
  alert: AlertCircle,
  warning: AlertTriangle,
  info: Info,
  'x-circle': XCircle,
  clock: Clock,
  'chevron-left': ChevronLeft,
  'chevron-right': ChevronRight,
  'chevron-down': ChevronDown,
  'arrow-right': ArrowRight,
  'external-link': ExternalLink,
  sparkles: Sparkles,
  flask: FlaskConical,
  activity: Activity,
  server: Server,
  inbox: Inbox,
  'file-check': FileCheck2,
  menu: Menu,
  'panel-close': PanelLeftClose,
  'panel-open': PanelLeftOpen,
  more: MoreHorizontal,
  'more-v': MoreVertical,
  x: X
}

const iconComponent = computed(() => ICON_MAP[props.name] || Info)
</script>

<template>
  <component
    :is="iconComponent"
    :size="size"
    :stroke-width="strokeWidth"
    class="admin-icon"
    aria-hidden="true"
  />
</template>
