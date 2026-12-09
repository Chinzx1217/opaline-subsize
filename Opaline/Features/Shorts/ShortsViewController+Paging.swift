import UIKit

// MARK: - Collection data source & paging

extension ShortsViewController: UICollectionViewDataSource {
    func collectionView(
        _ collectionView: UICollectionView,
        numberOfItemsInSection section: Int
    ) -> Int {
        videos.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: ShortsCell.reuseIdentifier, for: indexPath
        )
        guard let shortsCell = cell as? ShortsCell else {
            return cell
        }
        shortsCell.configure(with: videos[indexPath.item])
        return shortsCell
    }
}

extension ShortsViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        collectionView.bounds.size
    }

    func collectionView(
        _ collectionView: UICollectionView,
        didSelectItemAt indexPath: IndexPath
    ) {
        playerView.setPaused(!playerView.isPaused)
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        settleOnCurrentPage()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        settleOnCurrentPage()
    }

    private func settleOnCurrentPage() {
        let index = indexForCurrentOffset()
        guard index != attachedIndex else {
            return
        }
        attachPlayer(to: index)
    }
}

// MARK: - Hold for 2x

extension ShortsViewController {
    func addHoldBoostGesture() {
        let hold = UILongPressGestureRecognizer(
            target: self, action: #selector(holdChanged(_:))
        )
        hold.minimumPressDuration = 0.35
        collectionView.addGestureRecognizer(hold)
    }

    @objc
    private func holdChanged(_ gesture: UILongPressGestureRecognizer) {
        let held = gesture.state == .began || gesture.state == .changed
        playerView.setBoosted(held)
    }
}
