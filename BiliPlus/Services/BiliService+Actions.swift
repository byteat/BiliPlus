import Foundation

struct ActionResult: Error {
    let ok: Bool
    let message: String

    static func success(_ message: String) -> ActionResult {
        ActionResult(ok: true, message: message)
    }

    static func failure(_ message: String) -> ActionResult {
        ActionResult(ok: false, message: message)
    }
}

/// 当前登录用户对某个视频的互动状态（用于详情页进入时回填）。
struct VideoRelationState {
    let liked: Bool
    let disliked: Bool
    let coin: Int
    let favorited: Bool
}

private struct RelationStatusPayload: Decodable {
    let attribute: Int?
}

extension BiliService {
    func performAction(_ path: String, form: [String: String]) async -> ActionResult {
        guard CredentialStore.current != nil else {
            return .failure("请先登录")
        }
        do {
            let response = try await APIClient.shared.postForm(path, form: form)
            if response.code == 0 {
                return .success("")
            }
            return .failure(response.message ?? "操作失败（\(response.code)）")
        } catch {
            if case APIError.badStatus(401) = error {
                return .failure("请先登录")
            }
            return .failure("网络错误，请稍后重试")
        }
    }

    /// 评论点踩
    func hateComment(oid: Int, rpid: Int64, hated: Bool, type: Int = 1) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let result = await performAction(
            "/x/v2/reply/hate",
            form: [
                "oid": "\(oid)",
                "type": "\(type)",
                "rpid": "\(rpid)",
                "action": hated ? "1" : "0",
            ]
        )
        return result.ok ? .success(hated ? "已点踩" : "已取消点踩") : result
    }

    /// 举报评论
    func reportComment(oid: Int, rpid: Int64, reason: Int = 6, content: String? = nil, type: Int = 1) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        var form: [String: String] = [
            "oid": "\(oid)",
            "type": "\(type)",
            "rpid": "\(rpid)",
            "reason": "\(reason)",
            "scene": "main",
            "platform": "android",
            "gaia_source": "main_h5",
            "add_blacklist": "0",
        ]
        if let content { form["content"] = content }
        let result = await performAction("/x/v2/reply/report", form: form)
        return result.ok ? .success("举报已提交") : result
    }

    /// 评论点赞 / 取消点赞
    func likeComment(oid: Int, rpid: Int64, liked: Bool, type: Int = 1) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let result = await performAction(
            "/x/v2/reply/action",
            form: [
                "oid": "\(oid)",
                "type": "\(type)",
                "rpid": "\(rpid)",
                "action": liked ? "1" : "0",
            ]
        )
        return result.ok ? .success(liked ? "已点赞评论" : "已取消点赞") : result
    }

    func likeVideo(aid: Int, liked: Bool) async -> ActionResult {
        guard aid > 0 else { return .failure("缺少视频 ID") }
        let result = await performAction(
            "/x/web-interface/archive/like",
            form: ["aid": "\(aid)", "like": liked ? "1" : "2"]
        )
        return result.ok ? .success(liked ? "已点赞" : "已取消点赞") : result
    }

    /// 视频举报
    func reportVideo(aid: Int, reason: Int, content: String? = nil) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        var form: [String: String] = [
            "aid": "\(aid)",
            "reason": "\(reason)",
        ]
        if let content { form["content"] = content }
        let result = await performAction("/x/web-interface/report", form: form)
        return result.ok ? .success("举报已提交") : result
    }

    /// 视频点踩 / 取消点踩
    func dislikeVideo(aid: Int, disliked: Bool) async -> ActionResult {
        guard aid > 0 else { return .failure("缺少视频 ID") }
        let result = await performAction(
            "/x/web-interface/archive/del",
            form: ["aid": "\(aid)", "dislike": disliked ? "1" : "0"]
        )
        return result.ok ? .success(disliked ? "已点踩" : "已取消点踩") : result
    }

    /// 投币：multiply 为 1 或 2 枚，可选同时点赞。
    func coinVideo(aid: Int, multiply: Int = 1, alsoLike: Bool = false) async -> ActionResult {
        guard aid > 0 else { return .failure("缺少视频 ID") }
        let coins = max(1, min(2, multiply))
        let result = await performAction(
            "/x/web-interface/coin/add",
            form: [
                "aid": "\(aid)",
                "multiply": "\(coins)",
                "select_like": alsoLike ? "1" : "0",
            ]
        )
        return result.ok ? .success("已投 \(coins) 枚硬币") : result
    }

    /// 已登录时回填当前用户对视频的点赞/点踩/投币/收藏状态；未登录或接口失败返回 nil。
    func videoRelation(aid: Int) async -> VideoRelationState? {
        guard aid > 0, CredentialStore.current != nil else { return nil }
        struct RelationData: Decodable {
            let like: Int?
            let dislike: Int?
            let coin: Int?
            let favorite: Bool?
            let fav: Int?

            private enum CodingKeys: String, CodingKey { case like, dislike, coin, favorite, fav }

            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                like = try? c.decodeIfPresent(Int.self, forKey: .like)
                dislike = try? c.decodeIfPresent(Int.self, forKey: .dislike)
                coin = try? c.decodeIfPresent(Int.self, forKey: .coin)
                if let flag = try? c.decodeIfPresent(Bool.self, forKey: .favorite) {
                    favorite = flag
                } else if let number = try? c.decodeIfPresent(Int.self, forKey: .favorite) {
                    favorite = number != 0
                } else {
                    favorite = nil
                }
                fav = try? c.decodeIfPresent(Int.self, forKey: .fav)
            }
        }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/archive/relation",
                query: ["aid": "\(aid)"],
                as: RelationData.self
            )
            guard envelope.code == 0, let data = envelope.data else { return nil }
            return VideoRelationState(
                liked: (data.like ?? 0) != 0,
                disliked: (data.dislike ?? 0) != 0,
                coin: data.coin ?? 0,
                favorited: data.favorite ?? ((data.fav ?? 0) != 0)
            )
        } catch {
            return nil
        }
    }

    func addComment(aid: Int, message: String, root: Int64? = nil, parent: Int64? = nil) async -> ActionResult {
        await addComment(oid: aid, type: 1, message: message, root: root, parent: parent)
    }

    func addComment(oid: Int, type: Int = 1, message: String, root: Int64? = nil, parent: Int64? = nil) async -> ActionResult {
        guard oid > 0 else { return .failure("缺少评论目标 ID") }
        guard !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure("评论内容不能为空")
        }
        var form: [String: String] = [
            "oid": "\(oid)",
            "type": "\(type)",
            "plat": "1",
            "message": message,
        ]
        if let root { form["root"] = "\(root)" }
        if let parent { form["parent"] = "\(parent)" }
        let result = await performAction("/x/v2/reply/add", form: form)
        return result.ok ? .success("评论已发送") : result
    }

    /// 创建收藏夹
    func createFavoriteFolder(title: String, privacy: Int = 1, intro: String = "") async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return .failure("请输入收藏夹名称") }
        let result = await performAction(
            "/x/v3/fav/folder/add",
            form: [
                "title": name,
                "privacy": "\(privacy)",
                "intro": intro,
                "cover": "",
            ]
        )
        return result.ok ? .success("收藏夹已创建") : result
    }

    /// 删除收藏夹（支持多个 ID，逗号分隔）
    func deleteFavoriteFolders(ids: [Int]) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        guard !ids.isEmpty else { return .failure("没有选中的收藏夹") }
        let result = await performAction(
            "/x/v3/fav/folder/del",
            form: ["media_ids": ids.map(String.init).joined(separator: ","), "platform": "web"]
        )
        return result.ok ? .success("收藏夹已删除") : result
    }

    func favoriteVideo(aid: Int, favorite: Bool, folderID: Int? = nil) async -> ActionResult {
        guard aid > 0 else { return .failure("缺少视频 ID") }
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        if !favorite {
            // 取消收藏走 unfav-all：服务端会把该视频从所有收藏夹移除。
            // batch-deal 的 del_media_ids 只删指定收藏夹，对收藏在非默认夹的视频会出现「接口成功但仍在收藏夹」的假取消。
            let result = await performAction(
                "/x/v3/fav/resource/unfav-all",
                form: ["rid": "\(aid)", "type": "2"]
            )
            NSLog("%@", "[Fav] unfav-all aid=\(aid) ok=\(result.ok) message=\(result.message)")
            return result.ok ? .success("已取消收藏") : result
        }
        var targetFolder = folderID
        if targetFolder == nil {
            if AccountStore.shared.profile.mid == 0 {
                await AccountStore.shared.refreshProfile()
            }
            let mid = AccountStore.shared.profile.mid
            let folders = await favoriteFolders(mid: mid)
            guard let folder = folders.first(where: { $0.title.contains("默认") }) ?? folders.first else {
                return .failure("没有可用的收藏夹")
            }
            targetFolder = folder.id
        }
        guard let targetFolder else { return .failure("没有可用的收藏夹") }
        let result = await performAction(
            "/x/v3/fav/resource/batch-deal",
            form: [
                "resources": "\(aid):2",
                "add_media_ids": "\(targetFolder)",
                "del_media_ids": "",
            ]
        )
        NSLog("%@", "[Fav] batch-deal add aid=\(aid) folder=\(targetFolder) ok=\(result.ok) message=\(result.message)")
        return result.ok ? .success("已加入收藏") : result
    }

    /// 上传一张动态图片（真实接口 `/x/dynamic/feed/draw/upload_bfs`）
    func uploadDynamicImage(data: Data) async -> Result<UploadedDynamicImage, ActionResult> {
        guard CredentialStore.current != nil else { return .failure(.failure("请先登录")) }
        do {
            let image = try await APIClient.shared.uploadDynamicImage(data: data)
            return .success(image)
        } catch {
            return .failure(.failure("图片上传失败，请稍后重试"))
        }
    }

    /// 发布动态：纯文字或 1–9 张图片，支持评论权限（真实接口 `/x/dynamic/feed/create/dyn`）
    func publishDynamic(text: String, images: [UploadedDynamicImage] = [], replyOption: Int = 0) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !images.isEmpty else { return .failure("动态内容不能为空") }
        guard let mid = (AccountStore.shared.profile.mid as Int?), mid > 0 else {
            return .failure("账号信息未加载")
        }
        let uploadID = "\(mid)_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 1000...9999))"
        var option: [String: Any] = [:]
        if replyOption == 1 { option["up_choose_comment"] = 1 }
        if replyOption == 2 { option["close_comment"] = 1 }
        var dynReq: [String: Any] = [
            "content": [
                "contents": [
                    ["raw_text": trimmed, "type": 1, "biz_id": ""]
                ]
            ],
            "scene": images.isEmpty ? 1 : 2,
            "upload_id": uploadID,
            "meta": [
                "app_meta": ["from": "create.dynamic.web", "mobi_app": "web"]
            ]
        ]
        if !option.isEmpty { dynReq["option"] = option }
        if !images.isEmpty {
            dynReq["pics"] = images.map { image -> [String: Any] in
                [
                    "img_src": image.url,
                    "img_width": image.width,
                    "img_height": image.height,
                    "img_size": image.size,
                ]
            }
        }
        guard let json = try? JSONSerialization.data(withJSONObject: ["dyn_req": dynReq]),
              let jsonString = String(data: json, encoding: .utf8) else {
            return .failure("参数构造失败")
        }
        do {
            let response = try await APIClient.shared.postForm(
                "/x/dynamic/feed/create/dyn",
                form: ["dyn_req": jsonString]
            )
            return response.code == 0 ? .success("动态已发布") : .failure(response.message ?? "发布失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }

    /// 转发动态
    func repostDynamic(dynamicID: String, text: String) async -> ActionResult {
        guard !dynamicID.isEmpty else { return .failure("缺少动态 ID") }
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        guard let mid = (AccountStore.shared.profile.mid as Int?), mid > 0 else {
            return .failure("账号信息未加载")
        }
        let uploadID = "\(mid)_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 1000...9999))"
        let dynamicRequest: [String: Any] = [
            "content": [
                "contents": [
                    ["raw_text": text, "type": 1, "biz_id": ""]
                ]
            ],
            "scene": 4,
            "upload_id": uploadID,
            "meta": [
                "app_meta": ["from": "create.dynamic.web", "mobi_app": "web"]
            ]
        ]
        let webRepostSrc: [String: Any] = ["dyn_id_str": dynamicID]
        let body: [String: Any] = [
            "dyn_req": dynamicRequest,
            "web_repost_src": webRepostSrc,
        ]
        guard let json = try? JSONSerialization.data(withJSONObject: body),
              let jsonString = String(data: json, encoding: .utf8) else {
            return .failure("参数构造失败")
        }
        do {
            let response = try await APIClient.shared.postForm(
                "/x/dynamic/repost",
                form: ["dyn_req": jsonString, "platform": "web"]
            )
            return response.code == 0 ? .success("转发成功") : .failure(response.message ?? "转发失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }

    /// 动态点赞 / 取消点赞
    func thumbDynamic(dynamicID: String, like: Bool) async -> ActionResult {
        guard !dynamicID.isEmpty else { return .failure("缺少动态 ID") }
        guard let credential = CredentialStore.current else { return .failure("请先登录") }
        // 与参考实现一致：Dio 对 Map 默认发 application/json，csrf 只在 URL query，
        // JSON 体只有 dyn_id_str（字符串）、up（数字 1/2）、spmid；Referer/Origin 为 t.bilibili.com。
        // 此前发的是 application/x-www-form-urlencoded 且 body 重复带 csrf，服务端返回 4100001 参数错误。
        let up = like ? 1 : 2
        do {
            let response = try await APIClient.shared.postJSON(
                "/x/dynamic/feed/dyn/thumb",
                body: [
                    "dyn_id_str": dynamicID,
                    "up": up,
                    "spmid": "333.1365.0.0",
                ],
                query: ["csrf": credential.biliJCT],
                referer: "https://t.bilibili.com/",
                origin: "https://t.bilibili.com"
            )
            NSLog("%@", "[Dynamic] thumb dyn_id_str=\(dynamicID) up=\(up) code=\(response.code) message=\(response.message ?? "")")
            if response.code == 0 { return .success(like ? "已点赞" : "已取消点赞") }
            return .failure(response.message ?? "操作失败（\(response.code)）")
        } catch {
            NSLog("%@", "[Dynamic] thumb dyn_id_str=\(dynamicID) up=\(up) error=\(error.localizedDescription)")
            if case APIError.badStatus(401) = error { return .failure("请先登录") }
            return .failure("网络错误，请稍后重试")
        }
    }

    func followUser(mid: Int, follow: Bool) async -> ActionResult {
        guard mid > 0 else { return .failure("缺少用户 ID") }
        let result = await performAction(
            "/x/relation/modify",
            form: ["fid": "\(mid)", "act": follow ? "1" : "2", "re_src": "11"]
        )
        return result.ok ? .success(follow ? "已关注" : "已取消关注") : result
    }

    /// 拉黑 / 取消拉黑（`/x/relation/modify` act=5 拉黑，act=6 取消拉黑）
    func blockUser(mid: Int, block: Bool = true) async -> ActionResult {
        guard mid > 0 else { return .failure("缺少用户 ID") }
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let result = await performAction(
            "/x/relation/modify",
            form: ["fid": "\(mid)", "act": block ? "5" : "6", "re_src": "11"]
        )
        return result.ok ? .success(block ? "已拉黑该 UP 主" : "已取消拉黑") : result
    }

    func relationStatus(mid: Int) async -> Bool? {
        guard mid > 0, CredentialStore.current != nil else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/relation",
                query: ["fid": "\(mid)"],
                as: RelationStatusPayload.self
            )
            guard envelope.code == 0, let attribute = envelope.data?.attribute else { return nil }
            return attribute == 2 || attribute == 6
        } catch {
            return nil
        }
    }

    func addToWatchLater(aid: Int, bvid: String) async -> ActionResult {
        guard aid > 0 || !bvid.isEmpty else { return .failure("缺少视频信息") }
        var form: [String: String] = [:]
        if aid > 0 { form["aid"] = "\(aid)" }
        if !bvid.isEmpty { form["bvid"] = bvid }
        let result = await performAction("/x/v2/history/toview/add", form: form)
        return result.ok ? .success("已加入稍后再看") : result
    }

    func removeFromWatchLater(aid: Int) async -> ActionResult {
        guard aid > 0 else { return .failure("缺少视频 ID") }
        let result = await performAction(
            "/x/v2/history/toview/v2/dels",
            form: ["resources": "\(aid)"]
        )
        return result.ok ? .success("已移出稍后再看") : result
    }

    /// 清空稍后再看（真实接口 `/x/v2/history/toview/clear`，不带 clean_type 表示清空全部）
    func clearWatchLater() async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let result = await performAction("/x/v2/history/toview/clear", form: [:])
        return result.ok ? .success("已清空稍后再看") : result
    }

    /// 在收藏夹之间移动 / 复制视频（真实接口 `/x/v3/fav/resource/move` 或 `/copy`）。
    /// `resources` 格式为 `avid:2,avid:2`（2 = 视频稿件），与上游 `copyOrMoveFav` 一致。
    func transferFavoriteVideos(
        aids: [Int],
        from sourceID: Int,
        to targetID: Int,
        mode: FavTransferMode
    ) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let valid = aids.filter { $0 > 0 }
        guard !valid.isEmpty else { return .failure("请先选择视频") }
        guard sourceID > 0, targetID > 0, sourceID != targetID else {
            return .failure("请选择其他收藏夹")
        }
        if AccountStore.shared.profile.mid == 0 {
            await AccountStore.shared.refreshProfile()
        }
        let path = mode == .move ? "/x/v3/fav/resource/move" : "/x/v3/fav/resource/copy"
        let result = await performAction(
            path,
            form: [
                "src_media_id": "\(sourceID)",
                "tar_media_id": "\(targetID)",
                "mid": "\(AccountStore.shared.profile.mid)",
                "resources": valid.map { "\($0):2" }.joined(separator: ","),
                "platform": "web",
            ]
        )
        return result.ok ? .success(mode == .move ? "已移动 \(valid.count) 个视频" : "已复制 \(valid.count) 个视频") : result
    }
}
