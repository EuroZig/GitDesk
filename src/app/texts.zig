//! The app's words with values in them, which the app core formats and a view
//! model carries: a shell shows them as they are and substitutes nothing.
//! The words that never change are the machine's `texts` (src/words/en/machine.zig), and the
//! words of each language are tables of `src/words/`, which `say` formats
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
//!
//! The words are written by area, a file each in `texts/`; this file names
//! those the rest of the app core reads, by their area.

const words = @import("texts/words.zig");
const changes = @import("texts/changes.zig");
const withheld = @import("texts/withheld.zig");
const conflicts = @import("texts/conflicts.zig");
const confirmations = @import("texts/confirmations.zig");
const questions = @import("texts/questions.zig");
const form_dialogs = @import("texts/form_dialogs.zig");
const repositories = @import("texts/repositories.zig");
const history = @import("texts/history.zig");
const issues = @import("texts/issues.zig");
const times = @import("texts/times.zig");
const remote = @import("texts/remote.zig");
const calls = @import("texts/calls.zig");
const app_windows = @import("texts/app_windows.zig");
const outside = @import("texts/outside.zig");
const files = @import("texts/files.zig");
const completion = @import("texts/completion.zig");
const authors = @import("texts/authors.zig");
pub const log = @import("texts/log.zig");

pub const authorCount = authors.authorCount;
pub const noAuthorMatches = authors.noAuthorMatches;
pub const authorCommits = authors.authorCommits;
pub const issuesWorkedOn = authors.issuesWorkedOn;
pub const monthOf = authors.monthOf;
pub const yearOfDay = authors.yearOf;
pub const tick = authors.tick;
pub const weekHelp = authors.weekHelp;
pub const chartSummary = authors.chartSummary;

pub const completionHelp = completion.completionHelp;
pub const CompletedFiles = completion.Files;

pub const fileCount = files.fileCount;
pub const blameCommit = files.blameCommit;
pub const blameHelp = files.blameHelp;
pub const filesAt = files.filesAt;

pub const commitName = words.commitName;
pub const shortSha = words.shortSha;
pub const listed = words.listed;

pub const commitButton = changes.commitButton;
pub const branchLabel = changes.branchLabel;
pub const lastCommit = changes.lastCommit;
pub const amendingCommit = changes.amendingCommit;
pub const ignoreExtension = changes.ignoreExtension;
pub const discardSelected = changes.discardSelected;
pub const ignoreSelected = changes.ignoreSelected;
pub const copyPaths = changes.copyPaths;
pub const copyRelativePaths = changes.copyRelativePaths;
pub const ignoreFolder = changes.ignoreFolder;
pub const lfsFile = changes.lfsFile;
pub const lfsExtension = changes.lfsExtension;
pub const discardLines = changes.discardLines;
pub const discardRun = changes.discardRun;
pub const changedFiles = changes.changedFiles;
pub const shownFiles = changes.shownFiles;
pub const filterHidesAll = changes.filterHidesAll;
pub const filesSelected = changes.filesSelected;
pub const filterOption = changes.filterOption;
pub const commitOption = changes.commitOption;
pub const commitOptionsOn = changes.commitOptionsOn;

pub const fetchWithheld = withheld.fetchWithheld;
pub const pullWithheld = withheld.pullWithheld;
pub const pushWithheld = withheld.pushWithheld;
pub const pushBranchWithheld = withheld.pushBranchWithheld;
pub const remoteActionWithheld = withheld.remoteActionWithheld;
pub const stashWithheld = withheld.stashWithheld;
pub const patchFilesWithheld = withheld.patchFilesWithheld;
pub const applyPatchWithheld = withheld.applyPatchWithheld;
pub const stashCheckedWithheld = withheld.stashCheckedWithheld;
pub const createBranchWithheld = withheld.createBranchWithheld;
pub const checkoutWithheld = withheld.checkoutWithheld;
pub const closeIssueWithheld = withheld.closeIssueWithheld;
pub const syncIssuesWithheld = withheld.syncIssuesWithheld;
pub const editColumnsWithheld = withheld.editColumnsWithheld;
pub const editMirrorsWithheld = withheld.editMirrorsWithheld;
pub const reopenIssueWithheld = withheld.reopenIssueWithheld;
pub const renameBranchWithheld = withheld.renameBranchWithheld;
pub const worktreeRenameWithheld = withheld.worktreeRenameWithheld;
pub const deleteBranchWithheld = withheld.deleteBranchWithheld;
pub const restackWithheld = withheld.restackWithheld;
pub const mergeWithheld = withheld.mergeWithheld;
pub const commitWithheld = withheld.commitWithheld;
pub const continueWithheld = withheld.continueWithheld;
pub const mergeComparedWithheld = withheld.mergeComparedWithheld;
pub const compareWithheld = withheld.compareWithheld;
pub const compareToBranchWithheld = withheld.compareToBranchWithheld;
pub const selectedCommitsWithheld = withheld.selectedCommitsWithheld;
pub const entryWithheld = withheld.entryWithheld;
pub const widened = withheld.widened;
pub const oneFileWithheld = withheld.oneFileWithheld;
pub const diffToolWithheld = withheld.diffToolWithheld;
pub const filesWithheld = withheld.filesWithheld;
pub const severalFilesWithheld = withheld.severalFilesWithheld;

pub const banner = conflicts.banner;
pub const patchNotApplied = conflicts.patchNotApplied;
pub const conflictsDialog = conflicts.conflictsDialog;

pub const Asked = confirmations.Asked;
pub const confirmation = confirmations.confirmation;
pub const leaveOrBring = confirmations.leaveOrBring;
pub const moveToTrash = confirmations.moveToTrash;
pub const moveToTrashHere = confirmations.moveToTrashHere;
pub const inTheWay = confirmations.inTheWay;
pub const largeFiles = confirmations.largeFiles;
pub const Refused = confirmations.Refused;

pub const signIn = questions.signIn;
pub const passphraseMessage = questions.passphraseMessage;
pub const gitQuestion = questions.gitQuestion;

pub const formDialog = form_dialogs.formDialog;
pub const squashCommits = form_dialogs.squashCommits;
pub const renameBranch = form_dialogs.renameBranch;
pub const pushBranch = form_dialogs.pushBranch;
pub const pushBranchItem = form_dialogs.pushBranchItem;
pub const pushTracks = form_dialogs.pushTracks;
pub const newBranchBase = form_dialogs.newBranchBase;
pub const startGitFlow = form_dialogs.startGitFlow;
pub const gitFlowStarts = form_dialogs.gitFlowStarts;
pub const finishGitFlow = form_dialogs.finishGitFlow;
pub const finishGitFlowBranch = form_dialogs.finishGitFlowBranch;
pub const finishGitFlowItem = form_dialogs.finishGitFlowItem;
pub const gitFlowFinishes = form_dialogs.gitFlowFinishes;
pub const renameKeepsRemote = form_dialogs.renameKeepsRemote;
pub const renameRemote = form_dialogs.renameRemote;
pub const remoteUrlOf = form_dialogs.remoteUrlOf;
pub const tagAt = form_dialogs.tagAt;
pub const editMessageOf = form_dialogs.editMessageOf;
pub const noRemoteToPublish = form_dialogs.noRemoteToPublish;
pub const ssh_command_mark = form_dialogs.ssh_command_mark;
pub const underHome = words.underHome;
pub const clonesInto = form_dialogs.clonesInto;
pub const mergeInto = form_dialogs.mergeInto;
pub const rebaseTitle = form_dialogs.rebaseTitle;
pub const mergeStatus = form_dialogs.mergeStatus;
pub const rebaseStatus = form_dialogs.rebaseStatus;
pub const upToDate = form_dialogs.upToDate;
pub const cherryPickStatus = form_dialogs.cherryPickStatus;
pub const reviewMessage = form_dialogs.reviewMessage;
pub const reviewEmpty = form_dialogs.reviewEmpty;
pub const deleteBranches = form_dialogs.deleteBranches;
pub const reviewUnmerged = form_dialogs.reviewUnmerged;

pub const missingTitle = repositories.missingTitle;
pub const lastSeenAt = repositories.lastSeenAt;
pub const otherOwnerTitle = repositories.otherOwnerTitle;
pub const otherOwner = repositories.otherOwner;
pub const trustToContinue = repositories.trustToContinue;
pub const addsOtherOwners = repositories.addsOtherOwners;
pub const locateTitle = repositories.locateTitle;
pub const listedAlready = repositories.listedAlready;
pub const updateFrom = repositories.updateFrom;
pub const checkOut = repositories.checkOut;
pub const inNewWindow = repositories.inNewWindow;
pub const inWorktree = repositories.inWorktree;
pub const trackedBy = repositories.trackedBy;
pub const checkedOut = repositories.checkedOut;
pub const areaBadge = repositories.areaBadge;

pub const goesTo = history.goesTo;
pub const issueCount = issues.issueCount;
pub const noneShown = issues.noneShown;
pub const nonePickable = issues.nonePickable;
pub const noRefPickable = issues.noRefPickable;
pub const notPushed = issues.notPushed;
pub const unmerged = issues.unmerged;
pub const progress = issues.progress;
pub const waitsFor = issues.waitsFor;
pub const forgeIds = issues.forgeIds;
pub const aboutRefs = issues.aboutRefs;
pub const refMissing = issues.refMissing;
pub const refKind = issues.refKind;
pub const assignee = issues.assignee;
pub const assignees = issues.assignees;
pub const held = issues.held;
pub const graphLine = issues.graphLine;
pub const newState = issues.newState;
pub const removedStates = issues.removedStates;
pub const removedMirrors = issues.removedMirrors;
pub const mirrorRefusal = issues.mirrorRefusal;
pub const workflowRefusal = issues.workflowRefusal;
pub const commitCount = history.commitCount;
pub const signatureLine = history.signatureLine;
pub const commitsFound = history.commitsFound;
pub const reflogCount = history.reflogCount;
pub const refCount = history.refCount;
pub const refsCounted = history.refs;
pub const noRefMatches = history.noRefMatches;
pub const reflogByline = history.reflogByline;
pub const reflogMoved = history.reflogMoved;
pub const fileHistory = history.fileHistory;
pub const authorFilter = history.authorFilter;
pub const showCommitsBy = history.showCommitsBy;
pub const commitsBy = history.commitsBy;
pub const behindParent = history.behindParent;
pub const descriptionToggle = history.descriptionToggle;
pub const compareTitle = history.compareTitle;
pub const compareTab = history.compareTab;
pub const compareBadge = history.compareBadge;
pub const compareEmpty = history.compareEmpty;
pub const compareMerge = history.compareMerge;
pub const foreseen = history.foreseen;
pub const strategyDescription = history.strategyDescription;
pub const deleteTags = history.deleteTags;
pub const exportTag = history.exportTag;
pub const savedName = history.savedName;
pub const reorderCommits = history.reorderCommits;
pub const squashCommitsItem = history.squashCommitsItem;
pub const moving = history.moving;

pub const Clock = times.Clock;
pub const date = times.date;
pub const byline = times.byline;
pub const when = times.when;
pub const whenAt = times.whenAt;
pub const lastFetched = times.lastFetched;
pub const tipCommitted = times.tipCommitted;
pub const yearOf = times.yearOf;
pub const initials = times.initials;

pub const remoteButton = remote.remoteButton;
pub const remoteHelp = remote.remoteHelp;
pub const remoteBadge = remote.remoteBadge;
pub const remoteMenu = remote.remoteMenu;
pub const fetchRemote = remote.fetchRemote;

pub const statusUnread = calls.statusUnread;
pub const gitTooOld = calls.gitTooOld;
pub const Noticed = calls.Noticed;
pub const noticed = calls.noticed;
pub const operationOf = calls.operationOf;
pub const notice = calls.notice;
pub const issuesNotSynced = calls.issuesNotSynced;
pub const issueNotClosed = calls.issueNotClosed;
pub const lfsFailed = calls.lfsFailed;
pub const appErrorTitle = calls.appErrorTitle;
pub const errorTitle = calls.errorTitle;
pub const shellFailure = calls.shellFailure;
pub const lasts = calls.lasts;
pub const Lasting = calls.Lasting;
pub const lastingFailure = calls.lastingFailure;
pub const askedOf = calls.askedOf;
pub const doing = calls.doing;
pub const syncingIssues = calls.syncingIssues;

pub const noBranch = outside.noBranch;
pub const noCommit = outside.noCommit;
pub const noBranchHolds = outside.noBranchHolds;
pub const notInHistory = outside.notInHistory;
pub const toolTitle = outside.toolTitle;
pub const toolMessage = outside.toolMessage;

pub const about_name = app_windows.about_name;
pub const aboutVersion = app_windows.aboutVersion;
pub const keyMark = app_windows.keyMark;
pub const keyName = app_windows.keyName;
pub const starterTemplates = app_windows.starterTemplates;

test {
    _ = words;
    _ = changes;
    _ = withheld;
    _ = conflicts;
    _ = confirmations;
    _ = questions;
    _ = form_dialogs;
    _ = repositories;
    _ = history;
    _ = issues;
    _ = times;
    _ = remote;
    _ = calls;
    _ = app_windows;
    _ = outside;
    _ = files;
    _ = completion;
    _ = authors;
    _ = log;
}
