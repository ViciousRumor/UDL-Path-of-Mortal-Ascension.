'use strict';
(function (root) {
  const pathReview = typeof module === 'object' ? require('./ascension-review.js') : root.UDLPathReview;
  const deeds = typeof module === 'object' ? require('./ascension-deeds.js') : root.UDLDeeds;
  const epic = typeof module === 'object' ? require('./ascension-epic.js') : root.UDLEpic;

  function timestamp(value) {
    const time = typeof value === 'string' ? Date.parse(value) : NaN;
    if (!Number.isFinite(time) || new Date(time).toISOString() !== value) {
      throw Error('Invalid reconciliation timestamp.');
    }
    return time;
  }

  function creditId(draftId, questId) {
    return 'PATH-CREDIT:' + JSON.stringify([draftId, questId]);
  }

  // A Mandatory quest on a Path planned with picks (the Mandatory pool) is worth the pick Favor.
  function favorFits(favor, quest) {
    const P = typeof module === 'object' && module.exports ? require('./mandatory-picks.js') : globalThis.UDLPicks;
    return favor === quest.favor || Boolean(P && quest.type === 'Mandatory' && favor === P.favorOf(quest, {mandatoryPicks: true}));
  }

  function validateEntry(entry, quest) {
    const source = entry.pathCredit;
    if (source === undefined) return;
    if (!source || source.version !== 1 ||
        typeof source.draftId !== 'string' || !source.draftId.trim() || source.draftId.length > 200 ||
        !['pathReference', 'deedReference', 'reviewer'].every(key =>
          typeof source[key] === 'string' && source[key].trim() && source[key].length <= 4000) ||
        entry.ref.length > 4000 || source.category !== quest.type || !favorFits(source.favor, quest) ||
        !['Mandatory', 'Elective', 'Epic'].includes(source.category) ||
        entry.id !== creditId(source.draftId, quest.id)) {
      throw Error('Invalid Path credit history entry.');
    }
    timestamp(source.recordedAt);
  }

  function reconcile(record, approvedPath, judgments, register, quests) {
    if (!approvedPath || approvedPath.schema !== 'udl.ascension-council-review' ||
        approvedPath.version !== 1 || approvedPath.status !== 'Approved' ||
        approvedPath.review?.outcome !== 'Approved' || approvedPath.authority !== 'Unverified manual record') {
      throw Error('Approved Path required.');
    }
    const {draft, review, mentorReview} = approvedPath;
    pathReview.councilReview(draft, quests, mentorReview, {...review, confirmed: true});
    if (draft.character.trim().toLowerCase() !== record.character.trim().toLowerCase() ||
        draft.rank !== record.rank) {
      throw Error('Approved Path must match the loaded member and rank.');
    }
    const approvedAt = timestamp(review.recordedAt);
    if (approvedAt < timestamp(draft.createdAt) || review.recordedAt.slice(0, 10) < record.entry) {
      throw Error('Path approval predates the draft or rank entry.');
    }
    if (!Array.isArray(judgments) || !Array.isArray(register) ||
        judgments.length > 2000 || register.length > 2000) {
      throw Error('Expected judgment and Favor register arrays (up to 2,000 records each).');
    }

    const accepted = [];
    const entries = [];
    for (const credit of register) {
      if (credit?.draftId !== draft.draftId) continue;
      const matches = judgments.filter(judgment => {
        const subject = judgment?.schema === 'udl.epic-judgment'
          ? judgment.packet?.review?.customization : judgment?.petition;
        return judgment?.status === 'Verified' && subject?.draftId === draft.draftId &&
          subject.questId === credit.questId && judgment.review?.reference === credit.deedReference;
      });
      if (matches.length !== 1) throw Error('Exactly one matching verified judgment required for ' + credit.questId + '.');
      const judgment = matches[0];
      const expected = (judgment.schema === 'udl.epic-judgment' ? epic.credit : deeds.creditFavor)(
        approvedPath, judgment, quests, {...credit.authorization, confirmed: true}, accepted);
      const deedAt = timestamp(judgment.review.recordedAt);
      const creditAt = timestamp(credit.authorization.recordedAt);
      if (deedAt < approvedAt || creditAt < deedAt) {
        throw Error('Path approval, judgment and Favor authorization are out of order.');
      }
      expected.authorization.recordedAt = credit.authorization.recordedAt;
      const matchesCredit = Object.keys(expected).every(key => key === 'authorization'
        ? Object.keys(expected.authorization).every(field => expected.authorization[field] === credit.authorization[field])
        : expected[key] === credit[key]);
      if (!matchesCredit) throw Error('Favor credit does not match the verified judgment and catalog.');

      accepted.push(expected);
      entries.push({
        quest: expected.questId,
        id: creditId(draft.draftId, expected.questId),
        ref: expected.authorization.reference,
        pathCredit: {
          version: 1,
          draftId: draft.draftId,
          category: expected.category,
          favor: expected.favor,
          pathReference: review.reference.trim(),
          deedReference: expected.deedReference,
          reviewer: expected.authorization.reviewer,
          recordedAt: expected.authorization.recordedAt
        }
      });
    }
    if (!entries.length) throw Error('No promotion Favor credits match the approved Path.');
    return entries;
  }

  const api = {reconcile, validateEntry};
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.UDLPromotionCredit = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
