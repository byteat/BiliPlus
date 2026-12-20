import Foundation

struct DynamicVoteOption: Identifiable, Hashable, Decodable {
    let optIdx: Int?
    let optDesc: String?
    let cnt: Int?
    let imgURL: String?

    var id: Int { optIdx ?? 0 }

    private enum CodingKeys: String, CodingKey {
        case optIdx = "opt_idx"
        case optDesc = "opt_desc"
        case cnt
        case imgURL = "img_url"
    }
}

struct DynamicVoteDetail: Hashable {
    let voteID: Int
    let title: String
    let desc: String
    let endTime: Int
    let joinNum: Int
    let choiceCnt: Int
    let myVotes: [Int]
    let options: [DynamicVoteOption]

    var totalVotes: Int {
        options.reduce(0) { $0 + max($1.cnt ?? 0, 0) }
    }
}

private struct VoteInfoPayload: Decodable {
    struct Inner: Decodable {
        let voteID: Int?
        let title: String?
        let desc: String?
        let endTime: Int?
        let joinNum: Int?
        let choiceCnt: Int?
        let options: [DynamicVoteOption]?
        private enum CodingKeys: String, CodingKey {
            case voteID = "vote_id"
            case title, desc, options
            case endTime = "end_time"
            case joinNum = "join_num"
            case choiceCnt = "choice_cnt"
        }
    }
    let voteInfo: Inner?
    let myVotes: [Int]?
    private enum CodingKeys: String, CodingKey {
        case voteInfo = "vote_info"
        case myVotes = "my_votes"
    }
}

extension BiliService {
    /// 投票详情（真实接口 `/x/vote/vote_info`）
    func voteInfo(voteID: Int) async -> DynamicVoteDetail? {
        guard voteID > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/vote/vote_info",
                query: ["vote_id": "\(voteID)"],
                as: VoteInfoPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data, let info = payload.voteInfo else { return nil }
            return DynamicVoteDetail(
                voteID: info.voteID ?? voteID,
                title: info.title ?? "",
                desc: info.desc ?? "",
                endTime: info.endTime ?? 0,
                joinNum: info.joinNum ?? 0,
                choiceCnt: info.choiceCnt ?? 1,
                myVotes: payload.myVotes ?? [],
                options: info.options ?? []
            )
        } catch {
            return nil
        }
    }

    /// 提交投票（真实接口 `/x/vote/do_vote`）
    func submitVote(voteID: Int, optionIndexes: [Int], dynamicID: Int? = nil) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录后投票") }
        guard voteID > 0, !optionIndexes.isEmpty else { return .failure("请选择投票选项") }
        let credential = CredentialStore.current
        let body: [String: Any] = [
            "vote_id": voteID,
            "votes": optionIndexes,
            "voter_uid": AccountStore.shared.profile.mid,
            "status": 0,
            "op_bit": 0,
            "dynamic_id": dynamicID ?? 0,
            "csrf_token": credential?.biliJCT ?? "",
            "csrf": credential?.biliJCT ?? "",
        ]
        do {
            let response = try await APIClient.shared.postJSON(
                "/x/vote/do_vote",
                body: body,
                query: ["csrf": credential?.biliJCT ?? ""]
            )
            return response.code == 0 ? .success("投票成功") : .failure(response.message ?? "投票失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }
}
